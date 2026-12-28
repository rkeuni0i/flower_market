-- oddbud 데이터베이스. 설명은 supabase/README.md에 있다.
--
-- 규칙
--   1. 모든 테이블에 RLS를 켜고, 필요한 권한만 따로 준다.
--   2. 가격, 재고, 주문 상태처럼 속이면 안 되는 값은 함수로만 바꾼다.
--   3. 앱이 부르지 않는 함수는 API에 드러나지 않는 private에 둔다.

create schema private;
revoke all on schema private from public;
grant usage on schema private to anon, authenticated;
alter default privileges in schema private revoke execute on functions from public;

-- 새로 만드는 것이 저절로 공개되지 않게 한다.
alter default privileges in schema public revoke all on tables from anon, authenticated;
alter default privileges in schema public revoke execute on functions from anon, authenticated;
alter default privileges revoke execute on functions from public;

create type public.item_kind as enum ('flower', 'foliage', 'wrap', 'ribbon', 'labor');
create type public.shop_status as enum ('pending', 'approved', 'suspended', 'closed');
create type public.substitution as enum ('sameTone', 'similar', 'never');
create type public.order_status as enum
  ('received', 'making', 'ready', 'done', 'rejected', 'cancelled');

-- ── 테이블 ─────────────────────────────────────────────

-- 앱에 있는 꽃과 재료. key는 앱의 flowerKey, wrapKey, ribbonKey, laborKey와 같다.
create table public.catalog (
  key text primary key,
  name text not null,
  kind public.item_kind not null,
  tone text,
  form text,
  max_stems int -- 크기(labor)에만 있다.
);

create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  nickname text not null default ''
    check (char_length(nickname) <= 20 and nickname = btrim(nickname)),
  agreed_at timestamptz,
  suspended_at timestamptz,
  created_at timestamptz not null default now()
);

-- 저장한 꽃다발. 본인만 본다.
create table public.designs (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references public.profiles on delete cascade,
  name text not null check (char_length(name) between 1 and 20),
  bouquet jsonb not null
    check (jsonb_typeof(bouquet) = 'object' and octet_length(bouquet::text) <= 20000),
  updated_at timestamptz not null default now()
);
create index on public.designs (owner_id, updated_at desc);

create table public.posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null default auth.uid() references public.profiles on delete cascade,
  title text not null check (char_length(btrim(title)) between 1 and 20),
  text text not null default '' check (char_length(text) <= 200),
  occasion text not null check (occasion in ('birthday', 'anniversary', 'proposal',
    'graduation', 'thanks', 'opening', 'comfort', 'daily')),
  bouquet jsonb not null
    check (jsonb_typeof(bouquet) = 'object' and octet_length(bouquet::text) <= 20000
      and not bouquet ? 'budget'), -- 예산은 만든 사람만 알면 된다.
  like_count int not null default 0,
  order_count int not null default 0,
  removed_at timestamptz, -- 운영자가 내린 글
  created_at timestamptz not null default now()
);
create index on public.posts (created_at desc);
create index on public.posts (author_id);

create table public.post_likes (
  post_id uuid not null references public.posts on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);
create index on public.post_likes (user_id);

create table public.comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts on delete cascade,
  author_id uuid not null default auth.uid() references public.profiles on delete cascade,
  text text not null check (char_length(btrim(text)) between 1 and 100),
  removed_at timestamptz,
  created_at timestamptz not null default now()
);
create index on public.comments (post_id, created_at);
create index on public.comments (author_id);

create table public.blocks (
  blocker_id uuid not null default auth.uid() references public.profiles on delete cascade,
  blocked_id uuid not null references public.profiles on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);
create index on public.blocks (blocked_id);

-- 내가 숨긴 글과 댓글
create table public.hidden_items (
  user_id uuid not null default auth.uid() references public.profiles on delete cascade,
  target_id uuid not null,
  created_at timestamptz not null default now(),
  primary key (user_id, target_id)
);

-- 신고. 운영자만 읽는다.
create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid default auth.uid() references public.profiles on delete set null,
  post_id uuid references public.posts on delete cascade,
  comment_id uuid references public.comments on delete cascade,
  reason text not null check (char_length(btrim(reason)) between 1 and 200),
  resolved_at timestamptz,
  created_at timestamptz not null default now(),
  check (num_nonnulls(post_id, comment_id) = 1),
  unique (reporter_id, post_id),
  unique (reporter_id, comment_id)
);
create index on public.reports (post_id);
create index on public.reports (comment_id);

create table public.shops (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid unique references public.profiles on delete set null,
  name text not null check (char_length(btrim(name)) between 1 and 30),
  area text not null check (char_length(area) between 1 and 30),
  address text not null check (char_length(address) between 1 and 100),
  intro text not null default '' check (char_length(intro) <= 200),
  signature jsonb
    check (jsonb_typeof(signature) = 'object' and octet_length(signature::text) <= 20000),
  lat double precision not null check (lat between 33 and 39),
  lng double precision not null check (lng between 124 and 132),
  status public.shop_status not null default 'pending',
  daily_limit int not null default 5 check (daily_limit between 0 and 99),
  -- 쉬는 요일. 월요일이 1이다.
  closed_weekdays int[] not null default '{}'
    check (closed_weekdays <@ array[1, 2, 3, 4, 5, 6, 7]),
  stock_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);

-- 꽃집 확인에만 쓰는 정보. 손님에게 보이지 않는다.
create table public.shop_verifications (
  shop_id uuid primary key references public.shops on delete cascade,
  business_number text not null check (business_number ~ '^[0-9]{10}$'),
  phone text not null check (phone ~ '^[0-9]{9,11}$'),
  created_at timestamptz not null default now()
);

-- 꽃집이 파는 것과 가격
create table public.shop_items (
  shop_id uuid not null references public.shops on delete cascade,
  item_key text not null references public.catalog,
  listed boolean not null default true,
  -- 꽃은 남은 송이 수, 나머지는 있으면 1, 없으면 0이다.
  stock int not null default 0 check (stock between 0 and 999),
  -- 정하지 않은 가격은 null이고, 그 재료가 든 주문은 받지 않는다.
  price int check (price between 0 and 999999),
  deal boolean not null default false,
  primary key (shop_id, item_key)
);
create index on public.shop_items (item_key);

create table public.orders (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references public.shops,
  customer_id uuid references public.profiles on delete set null,
  customer_name text not null,
  post_id uuid references public.posts on delete set null,
  bouquet jsonb not null,
  swaps jsonb not null default '{}', -- 원래 꽃 번호 → 대신 쓸 꽃 번호
  pickup timestamptz not null,
  substitution public.substitution not null,
  price int not null,
  card text not null default '' check (char_length(card) <= 80),
  request text not null default '' check (char_length(request) <= 100),
  status public.order_status not null default 'received',
  reason text not null default '' check (char_length(reason) <= 100),
  photo_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index on public.orders (shop_id, pickup);
create index on public.orders (customer_id, created_at desc);
create index on public.orders (post_id);

create table public.reviews (
  order_id uuid primary key references public.orders on delete cascade,
  shop_id uuid not null references public.shops on delete cascade,
  author_id uuid references public.profiles on delete set null,
  stars int not null check (stars between 1 and 5),
  text text not null default '' check (char_length(text) <= 150),
  created_at timestamptz not null default now()
);
create index on public.reviews (shop_id, created_at desc);
create index on public.reviews (author_id);

-- ── 권한을 따질 때 쓰는 함수 ────────────────────────────
-- 규칙끼리 서로를 부르며 맴돌지 않도록 RLS를 거치지 않고 확인한다.

-- 닉네임을 정하고 약관에 동의했으며 정지되지 않은 사람인지
create function private.is_member() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and nickname <> ''
      and agreed_at is not null and suspended_at is null)
$$;

create function private.owns_shop(shop uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.shops where id = shop and owner_id = auth.uid())
$$;

create function private.ordered_from(shop uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.orders where shop_id = shop and customer_id = auth.uid())
$$;

create function private.shop_is_open(shop uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.shops where id = shop and status = 'approved')
$$;

-- 그 사람이 나를 차단했는지. 차단 목록은 남에게 보이지 않아 함수로 확인한다.
create function private.blocked_me(author uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.blocks where blocker_id = author and blocked_id = auth.uid())
$$;

create function private.post_author(post uuid) returns uuid
language sql stable security definer set search_path = '' as $$
  select author_id from public.posts where id = post
$$;

grant execute on function private.is_member(), private.owns_shop(uuid),
  private.ordered_from(uuid), private.blocked_me(uuid), private.post_author(uuid)
  to authenticated;
grant execute on function private.shop_is_open(uuid) to anon, authenticated;

-- ── 권한 규칙 ───────────────────────────────────────────

alter table public.catalog enable row level security;
alter table public.profiles enable row level security;
alter table public.designs enable row level security;
alter table public.posts enable row level security;
alter table public.post_likes enable row level security;
alter table public.comments enable row level security;
alter table public.blocks enable row level security;
alter table public.hidden_items enable row level security;
alter table public.reports enable row level security;
alter table public.shops enable row level security;
alter table public.shop_verifications enable row level security;
alter table public.shop_items enable row level security;
alter table public.orders enable row level security;
alter table public.reviews enable row level security;

revoke all on all tables in schema public from anon, authenticated;

grant select on public.catalog to anon, authenticated;
create policy "누구나 본다" on public.catalog for select using (true);

-- 닉네임은 공개하고, 동의와 정지 여부는 my_account()로 본인만 본다.
grant select (id, nickname) on public.profiles to anon, authenticated;
grant update (nickname) on public.profiles to authenticated;
create policy "누구나 본다" on public.profiles for select using (true);
create policy "내 닉네임만 바꾼다" on public.profiles for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()) and nickname <> '');

grant select, delete on public.designs to authenticated;
grant insert (id, name, bouquet, updated_at), update (name, bouquet, updated_at)
  on public.designs to authenticated;
create policy "내 꽃다발만" on public.designs for all to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

grant select (id, author_id, title, text, occasion, bouquet, like_count, order_count,
  created_at) on public.posts to anon, authenticated;
grant insert (title, text, occasion, bouquet), delete on public.posts to authenticated;
create policy "로그인 없이 본다" on public.posts for select to anon
  using (removed_at is null);
create policy "차단하고 숨긴 것은 빼고 본다" on public.posts for select to authenticated
  using (removed_at is null
    and not exists (select 1 from public.blocks b
      where b.blocker_id = (select auth.uid()) and b.blocked_id = posts.author_id)
    and not exists (select 1 from public.hidden_items h
      where h.user_id = (select auth.uid()) and h.target_id = posts.id));
create policy "회원이 올린다" on public.posts for insert to authenticated
  with check (author_id = (select auth.uid()) and (select private.is_member()));
create policy "내 글만 지운다" on public.posts for delete to authenticated
  using (author_id = (select auth.uid()));

-- 누가 좋아했는지는 본인만 알고, 남에게는 개수만 보인다.
grant select, delete on public.post_likes to authenticated;
grant insert (post_id) on public.post_likes to authenticated;
create policy "내 좋아요만 본다" on public.post_likes for select to authenticated
  using (user_id = (select auth.uid()));
create policy "보이는 글을 좋아한다" on public.post_likes for insert to authenticated
  with check (user_id = (select auth.uid()) and (select private.is_member())
    and exists (select 1 from public.posts p where p.id = post_id));
create policy "내 좋아요만 거둔다" on public.post_likes for delete to authenticated
  using (user_id = (select auth.uid()));

grant select (id, post_id, author_id, text, created_at)
  on public.comments to anon, authenticated;
grant insert (post_id, text), delete on public.comments to authenticated;
create policy "로그인 없이 본다" on public.comments for select to anon
  using (removed_at is null
    and exists (select 1 from public.posts p where p.id = post_id));
create policy "차단하고 숨긴 것은 빼고 본다" on public.comments for select to authenticated
  using (removed_at is null
    and exists (select 1 from public.posts p where p.id = post_id)
    and not exists (select 1 from public.blocks b
      where b.blocker_id = (select auth.uid()) and b.blocked_id = comments.author_id)
    and not exists (select 1 from public.hidden_items h
      where h.user_id = (select auth.uid()) and h.target_id = comments.id));
create policy "나를 차단하지 않은 사람의 글에 쓴다" on public.comments
  for insert to authenticated
  with check (author_id = (select auth.uid()) and (select private.is_member())
    and exists (select 1 from public.posts p where p.id = post_id)
    and not private.blocked_me(private.post_author(post_id)));
create policy "내 댓글만 지운다" on public.comments for delete to authenticated
  using (author_id = (select auth.uid()));

grant select, delete on public.blocks to authenticated;
grant insert (blocked_id) on public.blocks to authenticated;
create policy "내 차단 목록만" on public.blocks for all to authenticated
  using (blocker_id = (select auth.uid()))
  with check (blocker_id = (select auth.uid()));

grant select, delete on public.hidden_items to authenticated;
grant insert (target_id) on public.hidden_items to authenticated;
create policy "내가 숨긴 것만" on public.hidden_items for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

grant insert (post_id, comment_id, reason) on public.reports to authenticated;
create policy "보이는 것을 신고한다" on public.reports for insert to authenticated
  with check (reporter_id = (select auth.uid())
    and (post_id is null or exists (select 1 from public.posts p where p.id = post_id))
    and (comment_id is null
      or exists (select 1 from public.comments c where c.id = comment_id)));

-- 주인의 회원 번호는 공개하지 않는다. 사장님은 my_account()로 자기 꽃집을 찾는다.
grant select (id, name, area, address, intro, signature, lat, lng, status, daily_limit,
  closed_weekdays, stock_at) on public.shops to anon, authenticated;
-- 이름과 위치는 확인받은 것이므로 운영자만 바꾼다.
grant update (intro, signature, daily_limit, closed_weekdays, stock_at)
  on public.shops to authenticated;
create policy "확인된 꽃집을 본다" on public.shops for select to anon
  using (status = 'approved');
create policy "확인된 꽃집과 내 꽃집, 주문한 꽃집을 본다" on public.shops
  for select to authenticated
  using (status = 'approved' or private.owns_shop(id) or private.ordered_from(id));
create policy "사장님이 고친다" on public.shops for update to authenticated
  using (private.owns_shop(id)) with check (private.owns_shop(id));

grant select on public.shop_verifications to authenticated;
create policy "사장님만 본다" on public.shop_verifications for select to authenticated
  using (private.owns_shop(shop_id));

grant select on public.shop_items to anon, authenticated;
grant insert (shop_id, item_key, listed, stock, price, deal),
  update (listed, stock, price, deal), delete on public.shop_items to authenticated;
create policy "확인된 꽃집의 재료를 본다" on public.shop_items for select to anon
  using (private.shop_is_open(shop_id));
create policy "확인된 꽃집과 내 꽃집의 재료를 본다" on public.shop_items
  for select to authenticated
  using (private.shop_is_open(shop_id) or private.owns_shop(shop_id));
create policy "사장님이 올린다" on public.shop_items for insert to authenticated
  with check (private.owns_shop(shop_id));
create policy "사장님이 고친다" on public.shop_items for update to authenticated
  using (private.owns_shop(shop_id)) with check (private.owns_shop(shop_id));
create policy "사장님이 지운다" on public.shop_items for delete to authenticated
  using (private.owns_shop(shop_id));

-- 주문은 읽기만 준다. 넣고 바꾸는 것은 아래 함수로만 한다.
grant select on public.orders to authenticated;
create policy "손님과 그 꽃집만 본다" on public.orders for select to authenticated
  using (customer_id = (select auth.uid()) or private.owns_shop(shop_id));

grant select (order_id, shop_id, stars, text, created_at) on public.reviews
  to anon, authenticated;
grant insert (order_id, shop_id, stars, text) on public.reviews to authenticated;
create policy "누구나 본다" on public.reviews for select using (true);
create policy "찾아간 손님이 한 번 쓴다" on public.reviews for insert to authenticated
  with check (author_id = (select auth.uid()) and (select private.is_member())
    and exists (select 1 from public.orders o
      where o.id = order_id and o.shop_id = reviews.shop_id
        and o.customer_id = (select auth.uid()) and o.status = 'done'));
alter table public.reviews alter column author_id set default auth.uid();

-- ── 저절로 하는 일 ──────────────────────────────────────

create function private.on_signup() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id) values (new.id);
  return new;
end $$;
create trigger on_signup after insert on auth.users
  for each row execute function private.on_signup();

create function private.count_likes() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.posts set like_count = like_count + case tg_op when 'INSERT' then 1 else -1 end
    where id = coalesce(new.post_id, old.post_id);
  return null;
end $$;
create trigger count_likes after insert or delete on public.post_likes
  for each row execute function private.count_likes();

-- 도배를 막는다. 하루에 글 10개, 10분에 댓글 20개까지다.
create function private.limit_writing() returns trigger
language plpgsql security definer set search_path = '' as $$
declare n int;
begin
  -- 동시에 여러 번 보내 한도를 넘기지 못하게 한 사람의 쓰기를 줄 세운다.
  perform pg_advisory_xact_lock(hashtextextended(new.author_id::text, 0));
  if tg_table_name = 'posts' then
    select count(*) into n from public.posts
      where author_id = new.author_id and created_at > now() - interval '1 day';
    if n >= 10 then raise exception 'too_many'; end if;
  else
    select count(*) into n from public.comments
      where author_id = new.author_id and created_at > now() - interval '10 minutes';
    if n >= 20 then raise exception 'too_many'; end if;
  end if;
  return new;
end $$;
create trigger limit_writing before insert on public.posts
  for each row execute function private.limit_writing();
create trigger limit_writing before insert on public.comments
  for each row execute function private.limit_writing();

-- 탈퇴할 때 진행 중인 주문이 있으면 막고, 끝난 주문에서는 개인정보를 지운다.
create function private.on_leave() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if exists (
    select 1 from public.orders o join public.shops s on s.id = o.shop_id
    where o.status in ('received', 'making', 'ready')
      and (o.customer_id = old.id or s.owner_id = old.id)
  ) then raise exception 'active_orders'; end if;
  update public.orders
    set customer_name = '탈퇴한 손님', card = '', request = '', photo_path = null
    where customer_id = old.id;
  update public.shops set status = 'closed' where owner_id = old.id;
  delete from public.shop_verifications v using public.shops s
    where s.id = v.shop_id and s.owner_id = old.id;
  return old;
end $$;
create trigger on_leave before delete on public.profiles
  for each row execute function private.on_leave();
