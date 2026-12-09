begin;

-- 상품 금액은 원 단위입니다. 이미지 주소는 비워둘 수 있습니다.
create table if not exists public.products (
  id text primary key,
  name text not null,
  price integer not null check (price > 0),
  description text not null,
  image_url text,
  is_active boolean not null default true
);

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  customer_name text not null check (char_length(btrim(customer_name)) between 1 and 60),
  phone text not null check (phone ~ '^[0-9+() -]{7,30}$' and length(regexp_replace(phone, '[^0-9]', '', 'g')) between 7 and 15),
  items jsonb not null,
  total bigint not null check (total > 0),
  created_at timestamptz not null default now()
);

alter table public.products enable row level security;
alter table public.orders enable row level security;

-- 방문자 권한과 행 보안 정책을 함께 제한합니다.
revoke all on public.products, public.orders from public, anon, authenticated;
grant select on public.products to anon, authenticated;
grant insert (customer_name, phone, items) on public.orders to anon, authenticated;

drop policy if exists products_read on public.products;
create policy products_read on public.products for select
  to anon, authenticated using (true);

drop policy if exists orders_add on public.orders;
create policy orders_add on public.orders for insert
  to anon, authenticated with check (true);

-- 주문 요청의 상품 ID와 수량을 확인하고 DB 상품가로 합계를 계산합니다.
create or replace function public.aion_price_order()
returns trigger language plpgsql set search_path = '' as $$
declare
  priced_items jsonb;
  priced_total bigint;
  matched_count integer;
begin
  if jsonb_typeof(new.items) is distinct from 'array' then
    raise exception '주문 상품 목록이 필요합니다.';
  end if;

  if jsonb_array_length(new.items) not between 1 and 50 then
    raise exception '주문에 담을 수 있는 상품 종류는 1~50개입니다.';
  end if;

  select jsonb_agg(jsonb_build_object(
           'product_id', p.id, 'name', p.name, 'price', p.price, 'quantity', i.quantity
         ) order by p.id),
         sum(p.price::bigint * i.quantity), count(distinct p.id)
    into priced_items, priced_total, matched_count
    from jsonb_to_recordset(new.items) as i(product_id text, quantity integer)
    join public.products p on p.id = i.product_id and p.is_active
    where i.quantity between 1 and 99;

  if matched_count <> jsonb_array_length(new.items) then
    raise exception '판매 중인 상품을 중복 없이 담고 수량을 확인해 주세요.';
  end if;

  new.items := priced_items;
  new.total := priced_total;
  return new;
end;
$$;

drop trigger if exists aion_price_order on public.orders;
create trigger aion_price_order before insert on public.orders
  for each row execute function public.aion_price_order();

-- 같은 ID가 있으면 기존 내용을 유지합니다.
insert into public.products (id, name, price, description, image_url) values
  ('gw-01', '산업용 환경 게이트웨이', 249000, '현장의 환경 센서 데이터를 한곳에 모으는 게이트웨이입니다.', './img/gateway.svg'),
  ('gw-02', '무선 센서 게이트웨이', 189000, '여러 구역에 설치한 무선 센서의 데이터를 수집합니다.', './img/wireless.svg'),
  ('th-01', '실내 온습도 센서', 49000, '사무실과 회의실의 온도와 습도를 측정합니다.', './img/sensor.svg'),
  ('th-02', '디스플레이 온습도계', 69000, '기기 화면에서 현재 온도와 습도를 바로 확인할 수 있습니다.', './img/display.svg'),
  ('th-03', '외장 프로브 온습도 센서', 89000, '장비 본체에서 떨어진 위치의 온도와 습도를 측정합니다.', './img/probe.svg'),
  ('kit-01', '환경 모니터링 입문 세트', 299000, '게이트웨이와 온습도 센서로 구성한 환경 모니터링 세트입니다.', './img/kit.svg')
on conflict (id) do nothing;

commit;
