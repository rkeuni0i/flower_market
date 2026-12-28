-- 앱이 부르는 함수. 오류는 짧은 영어 이름으로 알리고, 앱이 우리말로 바꿔 보여 준다.

-- ── 내 계정 ─────────────────────────────────────────────

create function public.my_account() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'nickname', p.nickname,
    'agreed', p.agreed_at is not null,
    'suspended', p.suspended_at is not null,
    'shopId', s.id)
  from public.profiles p left join public.shops s on s.owner_id = p.id
  where p.id = auth.uid()
$$;

create function public.agree_to_terms() returns void
language sql security definer set search_path = '' as $$
  update public.profiles set agreed_at = coalesce(agreed_at, now()) where id = auth.uid()
$$;

-- ── 꽃집 ────────────────────────────────────────────────

-- 꽃집을 신청한다. 운영자가 status를 approved로 바꿔야 손님에게 보인다.
create function public.apply_shop(
  name text, area text, address text, lat double precision, lng double precision,
  business_number text, phone text
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare new_id uuid;
begin
  if not private.is_member() then raise exception 'not_member'; end if;
  insert into public.shops (owner_id, name, area, address, lat, lng)
    values (auth.uid(), btrim(name), area, address, lat, lng) returning id into new_id;
  insert into public.shop_verifications (shop_id, business_number, phone)
    values (new_id, business_number, phone);
  return new_id;
end $$;

-- 더하고 빼기는 주문과 겹쳐도 어긋나지 않게 지금 값에서 셈한다.
create function public.move_stock(shop uuid, item text, change int) returns int
language plpgsql security definer set search_path = '' as $$
declare result int;
begin
  if not private.owns_shop(shop) then raise exception 'not_owner'; end if;
  update public.shop_items set stock = least(999, greatest(0, stock + change))
    where shop_id = shop and item_key = item returning stock into result;
  update public.shops set stock_at = now() where id = shop;
  return result;
end $$;

-- 앞으로 2주 중 주문이 가득 찬 날. 다른 손님의 주문은 보여 주지 않고 날짜만 알려 준다.
create function public.full_days(shop uuid) returns setof date
language sql stable security definer set search_path = '' as $$
  select d.day
  from public.shops s
  cross join lateral (
    select ((now() at time zone 'Asia/Seoul')::date + n) as day
    from generate_series(1, 14) n) d
  where s.id = shop and s.status = 'approved'
    and s.daily_limit <= (
      select count(*) from public.orders o
      where o.shop_id = s.id and o.status in ('received', 'making', 'ready', 'done')
        and (o.pickup at time zone 'Asia/Seoul')::date = d.day)
$$;

-- 글과 주문에서 많이 쓰인 꽃. 셈법은 앱의 trendingFlowers와 같다.
create function public.trending_flowers() returns table (flower text, score bigint)
language sql stable security definer set search_path = '' as $$
  with used as (
    select bouquet, 1 + like_count / 10 + order_count * 2 as weight
      from public.posts where removed_at is null
    union all
    select bouquet, 3 from public.orders
      where status in ('received', 'making', 'ready', 'done')
  )
  select f.id, sum(u.weight)::bigint
  from used u
  cross join lateral (
    select distinct s ->> 'flower' as id
    from jsonb_array_elements(
      case when jsonb_typeof(u.bouquet -> 'stems') = 'array'
        then u.bouquet -> 'stems' else '[]' end) s) f
  join public.catalog c on c.key = 'f:' || f.id
  group by f.id order by 2 desc, 1
$$;

-- ── 주문 ────────────────────────────────────────────────

-- 앱이 보여 준 가격(expected_price)과 서버가 셈한 가격이 다르면 받지 않는다.
create function public.place_order(
  shop uuid, bouquet jsonb, pickup timestamptz, substitution public.substitution,
  swaps jsonb, expected_price int,
  card text default '', request text default '', post uuid default null
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  s public.shops;
  day date := (pickup at time zone 'Asia/Seoul')::date;
  today date := (now() at time zone 'Asia/Seoul')::date;
  size_max int;
  stem_count int;
  need record;
  item record;
  total int := 0;
  part int;
  taken int;
  new_id uuid;
begin
  if not private.is_member() then raise exception 'not_member'; end if;

  -- 한 꽃집의 주문을 줄 세워 마지막 한 송이가 두 번 팔리지 않게 한다.
  select * into s from public.shops where id = shop and status = 'approved' for update;
  if not found then raise exception 'shop_closed'; end if;
  if s.owner_id = auth.uid() then raise exception 'own_shop'; end if;
  perform 1 from public.shop_items where shop_id = shop order by item_key for update;

  -- 답을 기다리는 주문을 많이 걸어 재고를 묶어 두지 못하게 한다.
  perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text, 1));
  if (select count(*) from public.orders
      where customer_id = auth.uid() and status = 'received') >= 5 then
    raise exception 'too_many';
  end if;

  if day not between today + 1 and today + 14
    or extract(hour from pickup at time zone 'Asia/Seoul') not in (11, 13, 15, 17, 19)
    or date_trunc('hour', pickup) <> pickup
    or extract(isodow from day)::int = any (s.closed_weekdays) then
    raise exception 'day_closed';
  end if;
  if (select count(*) from public.orders o
      where o.shop_id = shop and o.status in ('received', 'making', 'ready', 'done')
        and (o.pickup at time zone 'Asia/Seoul')::date = day) >= s.daily_limit then
    raise exception 'day_full';
  end if;

  if jsonb_typeof(bouquet) is distinct from 'object'
    or octet_length(bouquet::text) > 20000
    or jsonb_typeof(bouquet -> 'stems') is distinct from 'array'
    or jsonb_typeof(swaps) is distinct from 'object' then
    raise exception 'bad_bouquet';
  end if;
  select max_stems into size_max from public.catalog
    where key = 's:' || (bouquet ->> 'size') and kind = 'labor';
  stem_count := jsonb_array_length(bouquet -> 'stems');
  if size_max is null or stem_count not between 1 and size_max then
    raise exception 'bad_bouquet';
  end if;

  -- 포장지, 리본, 제작비. 제작비에는 재고가 없다.
  for item in
    select k.kind, i.listed, i.stock, i.price
    from (values ('wrap', 'w:' || (bouquet ->> 'wrap')),
                 ('ribbon', 'r:' || (bouquet ->> 'ribbon')),
                 ('labor', 's:' || (bouquet ->> 'size'))) k (kind, key)
    left join public.shop_items i on i.shop_id = shop and i.item_key = k.key
  loop
    if item.kind <> 'labor' and (item.listed is not true or item.stock = 0) then
      raise exception 'out_of_stock';
    end if;
    if item.price is null then raise exception 'no_price'; end if;
    total := total + item.price;
  end loop;

  -- 꽃과 소재
  for need in
    select e.stem ->> 'flower' as id, count(*)::int as n
    from jsonb_array_elements(bouquet -> 'stems') e (stem) group by 1
  loop
    if swaps ? need.id then
      -- 손님이 고른 규칙에 맞고, 원래 꽃이 정말 모자랄 때만 바꿀 수 있다.
      if not exists (
        select 1 from public.catalog a
        join public.catalog b on b.key = 'f:' || (swaps ->> need.id)
        left join public.shop_items i on i.shop_id = shop and i.item_key = a.key
        where a.key = 'f:' || need.id and a.key <> b.key and a.kind = b.kind
          and (i.listed is not true or case a.kind
            when 'flower' then i.stock < need.n else i.stock = 0 end)
          and case substitution
            when 'sameTone' then a.tone = b.tone
            when 'similar' then a.form = b.form
            else false end
      ) then raise exception 'bad_swap'; end if;
    end if;
    -- 바꾼 꽃은 두 꽃 중 싼 값으로 셈한다.
    select min(case when i.deal then round(i.price * 0.8 / 100) * 100 else i.price end)
        filter (where i.item_key = 'f:' || need.id
          or i.item_key = 'f:' || (swaps ->> need.id))
      into part
      from public.shop_items i where i.shop_id = shop
        and exists (select 1 from public.shop_items t
          where t.shop_id = shop and t.price is not null
            and t.item_key = 'f:' || coalesce(swaps ->> need.id, need.id));
    if part is null then
      if exists (select 1 from public.shop_items t
        where t.shop_id = shop and t.listed and t.price is null
          and t.item_key = 'f:' || coalesce(swaps ->> need.id, need.id))
      then raise exception 'no_price'; else raise exception 'out_of_stock'; end if;
    end if;
    total := total + part * need.n;
  end loop;

  -- 실제로 쓸 꽃을 재고에서 뺀다. 소재는 세지 않고 있는지만 본다.
  for need in
    select coalesce(swaps ->> (e.stem ->> 'flower'), e.stem ->> 'flower') as id,
      count(*)::int as n
    from jsonb_array_elements(bouquet -> 'stems') e (stem) group by 1
  loop
    update public.shop_items i
      set stock = case c.kind when 'flower' then i.stock - need.n else i.stock end
      from public.catalog c
      where c.key = i.item_key and i.shop_id = shop and i.item_key = 'f:' || need.id
        and i.listed and i.stock >= case c.kind when 'flower' then need.n else 1 end;
    get diagnostics taken = row_count;
    if taken = 0 then raise exception 'out_of_stock'; end if;
  end loop;

  if total is distinct from expected_price then raise exception 'price_changed'; end if;

  insert into public.orders (shop_id, customer_id, customer_name, post_id, bouquet, swaps,
      pickup, substitution, price, card, request)
    select shop, auth.uid(), p.nickname,
      (select id from public.posts where id = post and removed_at is null),
      bouquet - 'budget',
      -- 이 꽃다발에 쓰인 것만 남긴다.
      coalesce((select jsonb_object_agg(k, v) from jsonb_each(swaps) x (k, v)
        where exists (select 1 from jsonb_array_elements(bouquet -> 'stems') e (stem)
          where e.stem ->> 'flower' = k)), '{}'),
      pickup, substitution, total, btrim(card), btrim(request)
    from public.profiles p where p.id = auth.uid()
    returning id into new_id;
  update public.posts set order_count = order_count + 1
    where id = post and removed_at is null;
  return new_id;
end $$;

-- 주문을 다음 단계로 옮긴다. 허락된 움직임은 아래 다섯 가지뿐이다.
create function public.move_order(
  order_id uuid, next public.order_status, reason text default '', photo text default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare o public.orders;
begin
  select * into o from public.orders where id = order_id for update;
  if not found then raise exception 'not_found'; end if;

  if next = 'cancelled' then
    if o.customer_id is distinct from auth.uid() then raise exception 'not_found'; end if;
  elsif not private.owns_shop(o.shop_id) then
    raise exception 'not_found';
  end if;

  if (o.status, next) not in (
    ('received', 'cancelled'), ('received', 'rejected'), ('received', 'making'),
    ('making', 'ready'), ('ready', 'done')) then
    raise exception 'wrong_status';
  end if;
  if next = 'rejected' and btrim(reason) = '' then raise exception 'no_reason'; end if;
  if photo is not null
    and (next <> 'ready' or private.photo_order(photo) is distinct from o.id) then
    raise exception 'bad_photo';
  end if;

  update public.orders set status = next, updated_at = now(),
      reason = case when next = 'rejected' then btrim(move_order.reason) else '' end,
      photo_path = coalesce(photo, photo_path)
    where id = o.id;

  -- 만들지 않게 된 꽃을 돌려놓는다. 그사이 내린 꽃은 다시 올리지 않는다.
  if next in ('cancelled', 'rejected') then
    update public.shop_items i set stock = least(999, i.stock + used.n)
      from (select 'f:' || coalesce(o.swaps ->> (e.stem ->> 'flower'),
              e.stem ->> 'flower') as key, count(*)::int as n
            from jsonb_array_elements(o.bouquet -> 'stems') e (stem) group by 1) used
      join public.catalog c on c.key = used.key and c.kind = 'flower'
      where i.shop_id = o.shop_id and i.item_key = used.key and i.listed;
  end if;
end $$;

-- 사진 경로 ‘주문번호/파일이름’에서 주문 번호를 꺼낸다.
create function private.photo_order(path text) returns uuid
language sql immutable set search_path = '' as $$
  select case when path ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}/[0-9a-zA-Z_-]+\.jpg$'
    then split_part(path, '/', 1)::uuid end
$$;

revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function public.full_days(uuid), public.trending_flowers()
  to anon, authenticated;
grant execute on function public.my_account(), public.agree_to_terms(),
  public.apply_shop(text, text, text, double precision, double precision, text, text),
  public.move_stock(uuid, text, int),
  public.place_order(uuid, jsonb, timestamptz, public.substitution, jsonb, int,
    text, text, uuid),
  public.move_order(uuid, public.order_status, text, text)
  to authenticated;
grant execute on function private.photo_order(text) to authenticated;

-- ── 완성 사진 ───────────────────────────────────────────

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('order-photos', 'order-photos', false, 3145728, array['image/jpeg']);

create policy "손님과 그 꽃집만 사진을 본다" on storage.objects
  for select to authenticated
  using (bucket_id = 'order-photos' and exists (
    select 1 from public.orders o where o.id = private.photo_order(name)));
create policy "만드는 중인 꽃집만 사진을 올린다" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'order-photos' and exists (
    select 1 from public.orders o where o.id = private.photo_order(name)
      and o.status = 'making' and private.owns_shop(o.shop_id)));

-- ── 실시간 알림 ─────────────────────────────────────────

-- 새 주문과 상태 변화를 앱에 바로 알린다. RLS가 그대로 적용된다.
alter publication supabase_realtime add table public.orders;
