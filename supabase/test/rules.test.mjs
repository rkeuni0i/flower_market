// 권한 규칙과 주문 처리를 확인한다: cd supabase/test && npm install && npm test
import { PGlite } from '@electric-sql/pglite';
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { beforeEach, test } from 'node:test';

const read = (path) => readFileSync(new URL(path, import.meta.url), 'utf8');
const sql = [
  read('supabase_stub.sql'),
  ...readdirSync(new URL('../migrations', import.meta.url)).sort()
    .map((f) => read(`../migrations/${f}`)),
];
const base = await PGlite.create();
for (const s of sql) await base.exec(s);

const ids = Object.fromEntries(['customer', 'other', 'owner', 'rival', 'newbie']
  .map((n, i) => [n, `00000000-0000-4000-8000-00000000000${i + 1}`]));
let db, shop, rivalShop;

/** 그 사람이 앱에서 하는 것처럼 실행한다. null이면 로그인하지 않은 사람이다. */
const as = (who, query, args = []) => db.transaction(async (tx) => {
  await tx.query(`select set_config('request.jwt.claim.sub', $1, true)`, [who ? ids[who] : '']);
  await tx.exec(`set local role ${who ? 'authenticated' : 'anon'}`);
  return (await tx.query(query, args)).rows;
});
const admin = async (query, args = []) => (await db.query(query, args)).rows;
const denied = (job, pattern = /permission denied|row-level security/) => assert.rejects(job, pattern);

const flowers = (...names) => ({
  version: 2, size: 'small', wrap: 'organza', ribbon: 'ivory', budget: 50000,
  stems: names.map((flower, order) => ({ flower, order })),
});
/** 앞으로 n일 뒤 서울 시각 hour시 */
const day = (n, hour = 15) => {
  const d = new Date(Date.now() + 9 * 3600e3 + n * 86400e3).toISOString().slice(0, 10);
  return `${d}T${String(hour).padStart(2, '0')}:00:00+09:00`;
};
const order = (who, o = {}) => as(who,
  `select place_order($1, $2, $3, $4, $5, $6, $7, $8, $9) id`,
  [o.shop ?? shop, o.bouquet ?? flowers('rose', 'rose', 'fern'), o.pickup ?? day(3),
    o.rule ?? 'sameTone', 'swaps' in o ? o.swaps : {}, 'price' in o ? o.price : 28500, '카드', '요청', o.post ?? null],
).then((r) => r[0].id);
const move = (who, id, next, reason = '', photo = null) =>
  as(who, 'select move_order($1, $2, $3, $4)', [id, next, reason, photo]);
const stock = async (key) => (await admin(
  'select stock from shop_items where shop_id = $1 and item_key = $2', [shop, key]))[0].stock;
const post = (who) => as(who,
  `insert into posts (title, occasion, bouquet) values ('글', 'daily', '{"stems": [{"flower": "rose"}]}') returning id`,
).then((r) => r[0].id);

beforeEach(async () => {
  await db?.close();
  db = await base.clone();
  for (const [name, id] of Object.entries(ids)) {
    await admin('insert into auth.users (id) values ($1)', [id]);
    if (name === 'newbie') continue;
    await as(name, 'update profiles set nickname = $1 where id = $2', [name, ids[name]]);
    await as(name, 'select agree_to_terms()');
  }
  const apply = (who, name) => as(who,
    `select apply_shop($1, '서울', '서울 어딘가 1', 37.5, 127, '1234567890', '0212345678') id`, [name],
  ).then((r) => r[0].id);
  shop = await apply('owner', '꽃집');
  rivalShop = await apply('rival', '옆 꽃집');
  await admin(`update shops set status = 'approved'`);
  await as('owner', `insert into shop_items (shop_id, item_key, stock, price) values
    ($1, 'f:rose', 5, 5000), ($1, 'f:tulip', 5, 4000), ($1, 'f:gerbera', 5, 3000),
    ($1, 'f:fern', 1, 2000), ($1, 'w:organza', 1, 8000), ($1, 'r:ivory', 1, 1500),
    ($1, 's:small', 0, 7000)`, [shop]);
});

test('모든 테이블에 RLS가 켜져 있고, 로그인하지 않은 사람은 정해진 것만 할 수 있다', async () => {
  assert.deepEqual(await admin(`select relname from pg_class
    where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity`), []);
  assert.deepEqual((await admin(`select p.proname from pg_proc p
    where pronamespace = 'public'::regnamespace and has_function_privilege('anon', oid, 'execute')
    order by 1`)).map((r) => r.proname), ['full_days', 'trending_flowers']);
  assert.deepEqual(await admin(`select table_name, privilege_type from information_schema.role_column_grants
    where grantee = 'anon' and table_schema = 'public' and privilege_type <> 'SELECT'`), []);
  assert.deepEqual(await admin(`select table_name from information_schema.role_table_grants
    where grantee in ('anon', 'authenticated') and table_schema = 'public'
    and privilege_type in ('TRUNCATE', 'TRIGGER', 'REFERENCES')`), []);
  for (const t of ['designs', 'orders', 'blocks', 'hidden_items', 'post_likes', 'reports', 'shop_verifications']) {
    await denied(as(null, `select * from ${t}`));
  }
  await post('customer');
  assert.equal((await as(null, 'select id, title from posts')).length, 1);
  assert.equal((await as(null, 'select id from shops')).length, 2);
});

test('회원 정보는 닉네임만 공개되고 남의 것을 바꿀 수 없다', async () => {
  assert.equal((await as('other', 'select id, nickname from profiles')).length, 5);
  await denied(as('other', 'select agreed_at from profiles'));
  await denied(as('other', 'select suspended_at from profiles'));
  await denied(as('other', 'update profiles set suspended_at = null'));
  await as('other', `update profiles set nickname = 'x'`);
  assert.equal((await admin(`select 1 from profiles where nickname = 'x'`)).length, 1);
  const [{ my_account: me }] = await as('owner', 'select my_account()');
  assert.deepEqual(me, { nickname: 'owner', agreed: true, suspended: false, shopId: shop });
});

test('저장한 꽃다발은 본인만 본다', async () => {
  await as('customer', `insert into designs (name, bouquet) values ('비밀', '{}')`);
  assert.equal((await as('customer', 'select * from designs')).length, 1);
  assert.equal((await as('other', 'select * from designs')).length, 0);
  assert.equal((await as('other', 'delete from designs returning id')).length, 0);
  await denied(as('other', 'insert into designs (owner_id, name, bouquet) values ($1, $2, $3)', [ids.customer, 'x', {}]));
});

test('글은 약관에 동의한 회원만 쓰고, 남의 글이나 좋아요 수는 건드릴 수 없다', async () => {
  await denied(post('newbie'));
  const id = await post('customer');
  await denied(as('other', `insert into posts (author_id, title, occasion, bouquet) values ($1, 'x', 'daily', '{}')`, [ids.customer]));
  await denied(as('customer', 'update posts set like_count = 999'));
  assert.equal((await as('other', 'delete from posts returning id')).length, 0);
  await assert.rejects(as('customer', `insert into posts (title, occasion, bouquet) values ('x', 'daily', '{"budget": 1}')`), /check/);

  await as('other', 'insert into post_likes (post_id) values ($1)', [id]);
  await assert.rejects(as('other', 'insert into post_likes (post_id) values ($1)', [id]), /duplicate/);
  assert.equal((await as('customer', 'select like_count from posts'))[0].like_count, 1);
  assert.equal((await as('customer', 'select * from post_likes')).length, 0);
  await as('other', 'delete from post_likes');
  assert.equal((await as('customer', 'select like_count from posts'))[0].like_count, 0);

  await admin('update profiles set suspended_at = now() where id = $1', [ids.customer]);
  await denied(post('customer'));
  await admin('update posts set removed_at = now()');
  assert.equal((await as(null, 'select id from posts')).length, 0);
});

test('차단하고 숨기고 신고한다', async () => {
  const id = await post('customer');
  await as('other', `insert into comments (post_id, text) values ($1, '안녕')`, [id]);
  await as('customer', 'insert into blocks (blocked_id) values ($1)', [ids.other]);
  assert.equal((await as('customer', 'select id from comments')).length, 0);
  assert.equal((await as('owner', 'select id from comments')).length, 1);
  await denied(as('other', `insert into comments (post_id, text) values ($1, '또')`, [id]));
  assert.equal((await as('other', 'select * from blocks')).length, 0);

  await as('owner', 'insert into hidden_items (target_id) values ($1)', [id]);
  assert.equal((await as('owner', 'select id from posts')).length, 0);
  assert.equal((await as('owner', 'select id from comments')).length, 0);

  await as('rival', `insert into reports (post_id, reason) values ($1, '광고')`, [id]);
  await assert.rejects(as('rival', `insert into reports (post_id, reason) values ($1, '광고')`, [id]), /duplicate/);
  await denied(as('rival', 'select * from reports'));
});

test('도배를 막는다', async () => {
  for (let i = 0; i < 10; i++) await post('customer');
  await assert.rejects(post('customer'), /too_many/);
});

test('꽃집은 확인받은 뒤 보이고, 주인만 정해진 것을 고친다', async () => {
  await admin(`update shops set status = 'pending' where id = $1`, [rivalShop]);
  assert.equal((await as(null, 'select id from shops')).length, 1);
  assert.equal((await as('customer', 'select id from shops')).length, 1);
  assert.equal((await as('rival', 'select id from shops')).length, 2);
  await denied(as('rival', `update shops set status = 'approved'`));
  await denied(as('owner', `update shops set name = '유명한 꽃집'`));
  await denied(as('customer', 'select owner_id from shops'));
  assert.equal((await as('customer', 'update shops set daily_limit = 0 returning id')).length, 0);
  assert.equal((await as('customer', 'select * from shop_verifications')).length, 0);
  assert.equal((await as('owner', 'select * from shop_verifications')).length, 1);
  await assert.rejects(as('owner', `select apply_shop('둘째', '서울', '주소', 37, 127, '1234567890', '0212345678')`), /duplicate/);

  assert.equal((await as('rival', 'update shop_items set price = 1 returning price')).length, 0);
  await denied(as('rival', `insert into shop_items (shop_id, item_key) values ($1, 'f:lily')`, [shop]));
  await denied(as('rival', 'update shop_items set shop_id = $1', [rivalShop]));
  await assert.rejects(as('rival', `select move_stock($1, 'f:rose', 9)`, [shop]), /not_owner/);
  assert.equal((await as('owner', `select move_stock($1, 'f:rose', -9) n`, [shop]))[0].n, 0);
});

test('주문하면 재고가 줄고, 그 손님과 꽃집만 본다', async () => {
  const p = await post('other');
  const id = await order('customer', { post: p });
  assert.equal(await stock('f:rose'), 3);
  assert.equal(await stock('f:fern'), 1);
  const [o] = await as('customer', 'select * from orders');
  assert.equal(o.id, id);
  assert.equal(o.price, 28500);
  assert.equal(o.customer_name, 'customer');
  assert.equal('budget' in o.bouquet, false);
  assert.equal((await as('owner', 'select * from orders')).length, 1);
  for (const who of ['other', 'rival', 'newbie']) {
    assert.equal((await as(who, 'select * from orders')).length, 0);
  }
  assert.equal((await admin('select order_count from posts'))[0].order_count, 1);
  await denied(as('customer', 'update orders set price = 1'));
  await denied(as('customer', 'delete from orders'));
  await denied(as('customer', `insert into orders (shop_id, customer_name, bouquet, pickup, substitution, price)
    values ($1, 'x', '{}', now(), 'never', 0)`, [shop]));
});

test('값, 날짜, 재고를 속인 주문은 받지 않고 재고도 그대로 둔다', async () => {
  const refuse = (o, error, who = 'customer') => assert.rejects(order(who, o), error);
  await refuse({ price: 1 }, /price_changed/);
  await refuse({ price: null }, /price_changed/);
  await refuse({ swaps: null }, /bad_bouquet/);
  await refuse({}, /not_member/, 'newbie');
  await refuse({}, /own_shop/, 'owner');
  await refuse({ pickup: day(0) }, /day_closed/);
  await refuse({ pickup: day(15) }, /day_closed/);
  await refuse({ pickup: day(3, 3) }, /day_closed/);
  await refuse({ bouquet: flowers() }, /bad_bouquet/);
  await refuse({ bouquet: flowers(...Array(8).fill('rose')) }, /bad_bouquet/);
  await refuse({ bouquet: flowers('unknown') }, /out_of_stock/);
  await refuse({ bouquet: flowers('lily') }, /out_of_stock/);
  await refuse({ bouquet: { ...flowers('rose'), wrap: 'noir' } }, /out_of_stock/);
  await refuse({ bouquet: { ...flowers('rose'), size: 'large' } }, /no_price/);
  await refuse({ bouquet: flowers(...Array(6).fill('rose')), price: 46500 }, /out_of_stock/);
  await refuse({ bouquet: { ...flowers('rose'), stems: 'x' } }, /bad_bouquet/);
  await refuse({ bouquet: { ...flowers('rose'), stems: [{}] } }, /out_of_stock|bad_bouquet/);
  await as('owner', `update shop_items set price = null where item_key = 'f:rose'`);
  await refuse({}, /no_price/);
  await as('owner', `update shop_items set price = 5000 where item_key = 'f:rose'`);
  await as('owner', 'update shops set closed_weekdays = $1', [[1, 2, 3, 4, 5, 6, 7]]);
  await refuse({}, /day_closed/);
  await admin(`update shops set status = 'suspended'`);
  await refuse({}, /shop_closed/);
  assert.equal(await stock('f:rose'), 5);
  assert.equal((await admin('select 1 from orders')).length, 0);
});

test('꽃은 모자랄 때만, 고른 규칙대로 바꾸고 싼 값을 받는다', async () => {
  const bouquet = flowers('rose', 'rose');
  const swaps = { rose: 'tulip' };
  await assert.rejects(order('customer', { bouquet, swaps, price: 24500 }), /bad_swap/);
  await as('owner', `update shop_items set stock = 1 where item_key = 'f:rose'`);
  await assert.rejects(order('customer', { bouquet, swaps, rule: 'never', price: 24500 }), /bad_swap/);
  await assert.rejects(order('customer', { bouquet, swaps, rule: 'similar', price: 24500 }), /bad_swap/);
  await assert.rejects(order('customer', { bouquet, swaps: { rose: 'gerbera' }, price: 22500 }), /bad_swap/);
  const id = await order('customer', { bouquet, swaps: { ...swaps, lily: 'rose' }, price: 24500 });
  assert.deepEqual((await admin('select swaps from orders'))[0].swaps, swaps);
  assert.equal(await stock('f:tulip'), 3);
  assert.equal(await stock('f:rose'), 1);
  await move('customer', id, 'cancelled');
  assert.equal(await stock('f:tulip'), 5);
});

test('할인은 앱과 같은 방법으로 반올림한다', async () => {
  // 앱: (3100 * 80 / 10000).round() * 100 = 2500
  await as('owner', `update shop_items set price = 3100, deal = true where item_key = 'f:rose'`);
  await order('customer', { bouquet: flowers('rose'), price: 19000 });
});

test('하루 한도와 기다리는 주문 수를 지킨다', async () => {
  await as('owner', 'update shops set daily_limit = 1');
  const bouquet = flowers('fern');
  const o = (n) => ({ bouquet, price: 18500, pickup: day(n) });
  await order('customer', o(1));
  await assert.rejects(order('other', o(1)), /day_full/);
  assert.equal((await as(null, 'select full_days($1) d', [shop])).length, 1);
  for (const n of [2, 3, 4, 5]) await order('customer', o(n));
  await assert.rejects(order('customer', o(6)), /too_many/);
});

test('주문은 정해진 사람이 정해진 순서로만 옮긴다', async () => {
  const id = await order('customer');
  for (const who of ['customer', 'other', 'rival']) {
    await assert.rejects(move(who, id, 'making'), /not_found/);
  }
  await assert.rejects(move('other', id, 'cancelled'), /not_found/);
  await assert.rejects(move('owner', id, 'done'), /wrong_status/);
  await assert.rejects(move('owner', id, 'rejected'), /no_reason/);
  await move('owner', id, 'making');
  await assert.rejects(move('customer', id, 'cancelled'), /wrong_status/);

  // 완성 사진
  const photo = `${id}/a1.jpg`;
  const upload = (who, name) => as(who, `insert into storage.objects (bucket_id, name) values ('order-photos', $1)`, [name]);
  await denied(upload('customer', photo));
  await denied(upload('rival', photo));
  await denied(upload('owner', 'x/a.jpg'));
  await upload('owner', photo);
  assert.equal((await as('customer', 'select * from storage.objects')).length, 1);
  assert.equal((await as('other', 'select * from storage.objects')).length, 0);
  assert.equal((await as(null, 'select * from storage.objects')).length, 0);
  await assert.rejects(move('owner', id, 'ready', '', `${shop}/a.jpg`), /bad_photo/);
  await move('owner', id, 'ready', '', photo);

  // 후기
  const review = (who) => as(who, 'insert into reviews (order_id, shop_id, stars) values ($1, $2, 5)', [id, shop]);
  await denied(review('customer'));
  await move('owner', id, 'done');
  await denied(review('owner'));
  await denied(as('customer', 'insert into reviews (order_id, shop_id, stars) values ($1, $2, 1)', [id, rivalShop]));
  await review('customer');
  await assert.rejects(review('customer'), /duplicate/);
  assert.equal((await as(null, 'select stars from reviews')).length, 1);
});

test('꽃집이 거절하면 까닭이 남고 재고가 돌아온다', async () => {
  const id = await order('customer');
  await move('owner', id, 'rejected', '꽃을 구할 수 없어요');
  assert.equal(await stock('f:rose'), 5);
  assert.equal((await as('customer', 'select reason from orders'))[0].reason, '꽃을 구할 수 없어요');
});

test('많이 쓰인 꽃을 센다', async () => {
  await post('customer');
  await order('customer');
  assert.deepEqual(await as(null, 'select * from trending_flowers()'),
    [{ flower: 'rose', score: 4 }, { flower: 'fern', score: 3 }]);
});

test('탈퇴하면 개인정보를 지우고, 진행 중인 주문이 있으면 막는다', async () => {
  const id = await order('customer');
  await post('customer');
  const leave = (who) => admin('delete from auth.users where id = $1', [ids[who]]);
  await assert.rejects(leave('customer'), /active_orders/);
  await assert.rejects(leave('owner'), /active_orders/);
  for (const s of ['making', 'ready', 'done']) await move('owner', id, s);
  await leave('customer');
  const [o] = await admin('select customer_id, customer_name, card, request from orders');
  assert.deepEqual(o, { customer_id: null, customer_name: '탈퇴한 손님', card: '', request: '' });
  assert.equal((await admin('select 1 from posts')).length, 0);
  await leave('owner');
  assert.equal((await admin('select status from shops where id = $1', [shop]))[0].status, 'closed');
  assert.equal((await admin('select 1 from shop_verifications where shop_id = $1', [shop])).length, 0);
});

test('앱에서 탈퇴하면 내 것만 지우고, 완성 사진이 남아 있으면 막는다', async () => {
  await as('customer', `insert into designs (name, bouquet) values ('내 것', '{}')`);
  await as('other', `insert into designs (name, bouquet) values ('남의 것', '{}')`);
  await denied(as(null, 'select leave()'));
  const id = await order('customer');
  await assert.rejects(as('customer', 'select leave()'), /active_orders/);
  for (const s of ['making', 'ready', 'done']) await move('owner', id, s);
  await admin('update orders set photo_path = $1 where id = $2', [`${id}/a.jpg`, id]);
  await assert.rejects(as('customer', 'select leave()'), /has_photos/);
  await assert.rejects(as('owner', 'select leave()'), /has_photos/);
  await admin('update orders set photo_path = null where id = $1', [id]);
  await as('customer', 'select leave()');
  assert.equal((await admin('select 1 from auth.users where id = $1', [ids.customer])).length, 0);
  assert.deepEqual(await admin('select name from designs'), [{ name: '남의 것' }]);
});
