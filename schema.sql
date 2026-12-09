-- =====================================================================
-- AION GATE 연습용 쇼핑몰 · Supabase 데이터베이스 설정
-- ---------------------------------------------------------------------
-- 사용법: Supabase 대시보드 > SQL Editor 에 이 파일 전체를 붙여 넣고 Run.
--         여러 번 실행해도 오류가 나지 않도록 작성했습니다.
-- 만드는 것:
--   1) products : 상품 표 (누구나 "조회"만 가능)
--   2) orders   : 주문 표 (누구나 "추가"만 가능, 조회·수정·삭제 불가)
--   3) 예시 상품 6개
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. 상품 표 (products)
-- ---------------------------------------------------------------------
create table if not exists public.products (
  id          bigint generated always as identity primary key,  -- 상품 번호 (자동)
  name        text    not null unique,                          -- 상품명 (중복 불가)
  price       integer not null check (price >= 0),              -- 가격(원)
  description text    not null default '',                      -- 설명
  image_url   text,                                             -- 이미지 주소 (비워도 됨 → 화면에 색 배경 + 상품명)
  is_active   boolean not null default true,                    -- 판매 여부 (false 면 화면에서 숨김)
  sort_order  integer not null default 0,                       -- 화면 정렬 순서 (작을수록 앞)
  created_at  timestamptz not null default now()                -- 등록 시각
);

comment on table  public.products           is 'AION GATE 상품 목록';
comment on column public.products.price     is '가격(원)';
comment on column public.products.image_url is '비어 있으면 화면에서 색 배경 + 상품명으로 표시';
comment on column public.products.is_active is '판매 여부';


-- ---------------------------------------------------------------------
-- 2. 주문 표 (orders)
-- ---------------------------------------------------------------------
create table if not exists public.orders (
  id            uuid primary key default gen_random_uuid(),     -- 주문 번호 (자동)
  customer_name text    not null
                check (char_length(customer_name) between 1 and 30),       -- 주문자 이름
  phone         text    not null
                check (phone ~ '^[0-9-]{9,20}$'),                          -- 연락처 (숫자와 - 만)
  items         jsonb   not null
                check (jsonb_typeof(items) = 'array'
                       and jsonb_array_length(items) between 1 and 50),    -- 주문 상품 목록
  total_price   integer not null check (total_price >= 0),                 -- 합계(원)
  created_at    timestamptz not null default now()                        -- 주문 시각
);

comment on table  public.orders       is 'AION GATE 주문 (연습용, 실제 결제 없음)';
comment on column public.orders.items is '[{product_id, name, price, qty, subtotal}, ...]';


-- ---------------------------------------------------------------------
-- 3. RLS(행 단위 보안) 켜기
--    켜 두면 아래에 만든 정책에 해당하는 동작만 허용됩니다.
-- ---------------------------------------------------------------------
alter table public.products enable row level security;
alter table public.orders   enable row level security;


-- ---------------------------------------------------------------------
-- 4. 정책
--    · products : 누구나 조회(select)만
--    · orders   : 누구나 추가(insert)만
--    · 그 밖의 정책(orders 조회·수정·삭제)은 만들지 않습니다.
--    다시 실행해도 되도록, 같은 이름의 정책을 먼저 지우고 새로 만듭니다.
-- ---------------------------------------------------------------------
drop policy if exists "products: 누구나 조회" on public.products;
create policy "products: 누구나 조회"
  on public.products
  for select
  to anon, authenticated
  using (true);

drop policy if exists "orders: 누구나 추가" on public.orders;
create policy "orders: 누구나 추가"
  on public.orders
  for insert
  to anon, authenticated
  with check (true);


-- ---------------------------------------------------------------------
-- 5. 공개 키(anon/publishable)로 접근할 수 있게 권한 부여
--    (프로젝트 설정에 따라 자동으로 주어지지 않는 경우가 있어 명시합니다.
--     실제로 무엇을 할 수 있는지는 위의 RLS 정책이 결정합니다.)
-- ---------------------------------------------------------------------
grant usage  on schema public    to anon, authenticated;
grant select on public.products  to anon, authenticated;
grant insert on public.orders    to anon, authenticated;


-- ---------------------------------------------------------------------
-- 6. 예시 상품 6개
--    이미 같은 상품명이 있으면 건너뜁니다(on conflict do nothing).
--    image_url 은 GitHub 에 올린 img 폴더 기준 경로입니다.
--    AQ-30 · WL-5 는 일부러 비워 두었습니다 → 화면에서 색 배경 + 상품명으로 보이는지 확인용.
--    (나중에 'img/products/aq-30.svg', 'img/products/wl-5.svg' 를 넣으면 그림이 나옵니다.)
-- ---------------------------------------------------------------------
insert into public.products (name, price, description, image_url, is_active, sort_order) values
  ('환경 게이트웨이 GW-100', 189000,
   'LoRa·BLE·Zigbee 센서 데이터를 모아 유선 LAN으로 전송하는 실내용 게이트웨이. 센서 최대 100대 연결.',
   'img/products/gw-100.svg', true, 10),
  ('LTE 게이트웨이 GW-200', 289000,
   '유선 인터넷이 없는 창고·현장용. LTE 통신으로 센서 데이터를 바로 클라우드에 올립니다.',
   'img/products/gw-200-lte.svg', true, 20),
  ('무선 온습도 센서 TH-10', 39000,
   '손바닥보다 작은 무선 온습도 센서. 온도 ±0.3℃, 습도 ±3%RH. 배터리로 최대 2년 사용.',
   'img/products/th-10.svg', true, 30),
  ('디스플레이 온습도 센서 TH-20', 59000,
   '전자잉크 화면으로 현재 온도·습도를 바로 확인. 사무실·회의실·서버실 벽면 부착형.',
   'img/products/th-20-display.svg', true, 40),
  ('공기질 센서 AQ-30', 129000,
   'CO₂·온도·습도를 함께 측정하는 실내 공기질 센서. 환기 시점 알림에 활용합니다.',
   null, true, 50),
  ('누수 감지 센서 WL-5', 29000,
   '바닥에 두면 물이 닿는 즉시 게이트웨이로 알림을 보내는 누수 감지 센서.',
   null, true, 60)
on conflict (name) do nothing;


-- ---------------------------------------------------------------------
-- (참고) 확인용 쿼리 — 필요할 때 따로 실행해 보세요.
--   select * from public.products order by sort_order;
--   select * from public.orders order by created_at desc;   -- 대시보드에서는 보입니다
-- ---------------------------------------------------------------------
