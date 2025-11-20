-- Общее количество записей в каждой таблице
SELECT 'airlines' AS table_name, COUNT(*) AS total_rows FROM "airlines"
UNION ALL
SELECT 'airports', COUNT(*) FROM "airports"
UNION ALL
SELECT 'passengers', COUNT(*) FROM "passengers"
UNION ALL
SELECT 'agents', COUNT(*) FROM "agents"
UNION ALL
SELECT 'flights', COUNT(*) FROM "flights"
UNION ALL
SELECT 'bookings', COUNT(*) FROM "bookings"
UNION ALL
SELECT 'tickets', COUNT(*) FROM "tickets"
UNION ALL
SELECT 'fare_rules', COUNT(*) FROM "fare_rules"
UNION ALL
SELECT 'itineraries', COUNT(*) FROM "itineraries";

-- Список всех бронирований с пассажиром, агентом и номером билета
SELECT
  b.booking_reference,
  b.created_date,
  p.first_name || ' ' || p.last_name AS passenger_name,
  a.login AS agent_login,
  t.ticket_number,
  t.total_fare,
  t.currency
FROM "bookings" b
JOIN "passengers" p ON p.passengers_id = b.passengers_id
JOIN "agents" a ON a.agent_id = b.agent_id
LEFT JOIN "tickets" t ON t.booking_reference = b.booking_reference
ORDER BY b.created_date DESC;

-- Маршрут для каждого билета с сегментами рейсов
SELECT
  t.ticket_number,
  i.segment_number,
  f.flight_number,
  f.departure_airport_code,
  f.arrival_airport_code,
  f.scheduled_departure,
  f.scheduled_arrival,
  i.travel_class,
  i.seat_number,
  i.fare_basis_code
FROM "tickets" t
JOIN "itineraries" i ON i.ticket_id = t.ticket_id
JOIN "flights" f ON f.flight_id = i.flight_id
ORDER BY t.ticket_number, i.segment_number;

-- Рейсы с названиями авиакомпании и аэропортов
SELECT
  f.flight_number,
  al.airline_name,
  dep.airport_name AS departure_airport,
  arr.airport_name AS arrival_airport,
  f.scheduled_departure,
  f.scheduled_arrival
FROM "flights" f
JOIN "airlines" al ON al.airline_code = f.airline_code
JOIN "airports" dep ON dep.airport_code = f.departure_airport_code
JOIN "airports" arr ON arr.airport_code = f.arrival_airport_code
ORDER BY f.scheduled_departure;

-- Максимальное количество бронирований, сделанных клиентом за любой временной интервал
WITH daily_bookings AS (
  SELECT
    p.passengers_id,
    DATE(b.created_date) AS booking_date,
    COUNT(*) AS bookings_per_day
  FROM "passengers" p
  JOIN "bookings" b ON b.passengers_id = p.passengers_id
  GROUP BY p.passengers_id, DATE(b.created_date)
),
weekly_bookings AS (
  SELECT
    p.passengers_id,
    DATE_TRUNC('week', b.created_date) AS week_start,
    COUNT(*) AS bookings_per_week
  FROM "passengers" p
  JOIN "bookings" b ON b.passengers_id = p.passengers_id
  GROUP BY p.passengers_id, DATE_TRUNC('week', b.created_date)
),
monthly_bookings AS (
  SELECT
    p.passengers_id,
    DATE_TRUNC('month', b.created_date) AS month_start,
    COUNT(*) AS bookings_per_month
  FROM "passengers" p
  JOIN "bookings" b ON b.passengers_id = p.passengers_id
  GROUP BY p.passengers_id, DATE_TRUNC('month', b.created_date)
),
sliding_30days AS (
  SELECT
    p.passengers_id,
    b.created_date::date AS booking_date,
    COUNT(*) OVER (
      PARTITION BY p.passengers_id 
      ORDER BY b.created_date::date 
      RANGE BETWEEN INTERVAL '30 days' PRECEDING AND CURRENT ROW
    ) AS bookings_in_30days
  FROM "passengers" p
  JOIN "bookings" b ON b.passengers_id = p.passengers_id
),
aggregated_max AS (
  SELECT
    p.passengers_id,
    p.first_name,
    p.last_name,
    COALESCE((SELECT MAX(bookings_per_day) FROM daily_bookings WHERE passengers_id = p.passengers_id), 0) AS max_bookings_per_day,
    COALESCE((SELECT MAX(bookings_per_week) FROM weekly_bookings WHERE passengers_id = p.passengers_id), 0) AS max_bookings_per_week,
    COALESCE((SELECT MAX(bookings_per_month) FROM monthly_bookings WHERE passengers_id = p.passengers_id), 0) AS max_bookings_per_month,
    COALESCE((SELECT MAX(bookings_in_30days) FROM sliding_30days WHERE passengers_id = p.passengers_id), 0) AS max_bookings_30days
  FROM "passengers" p
  WHERE EXISTS (SELECT 1 FROM "bookings" b WHERE b.passengers_id = p.passengers_id)
)
SELECT
  passengers_id,
  first_name,
  last_name,
  max_bookings_per_day,
  max_bookings_per_week,
  max_bookings_per_month,
  max_bookings_30days,
  GREATEST(
    max_bookings_per_day,
    max_bookings_per_week,
    max_bookings_per_month,
    max_bookings_30days
  ) AS max_bookings_any_interval
FROM aggregated_max
WHERE GREATEST(
  max_bookings_per_day,
  max_bookings_per_week,
  max_bookings_per_month,
  max_bookings_30days
) > 1
ORDER BY max_bookings_any_interval DESC, last_name, first_name;

-- Билеты и связанные правила тарифа
SELECT
  t.ticket_number,
  i.segment_number,
  fr.rule_type,
  fr.rule_description
FROM "tickets" t
JOIN "itineraries" i ON i.ticket_id = t.ticket_id
JOIN "fare_rules" fr ON fr.fare_basis_code = i.fare_basis_code
ORDER BY t.ticket_number, i.segment_number;

