-- 회원 탈퇴. 회원 정보를 지우면 private.on_leave가 주문의 개인정보까지 정리한다.
create function public.leave() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'not_member'; end if;
  -- 완성 사진 파일은 SQL로 지울 수 없다. 남기고 탈퇴되지 않게 막고, 주문을
  -- 앱에 연결할 때 파일을 먼저 지우는 서버 함수로 바꾼다.
  if exists (
    select 1 from public.orders o join public.shops s on s.id = o.shop_id
    where o.photo_path is not null
      and (o.customer_id = auth.uid() or s.owner_id = auth.uid())
  ) then raise exception 'has_photos'; end if;
  delete from auth.users where id = auth.uid();
end $$;

revoke execute on function public.leave() from public, anon, authenticated;
grant execute on function public.leave() to authenticated;
