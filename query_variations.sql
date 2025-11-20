-- ВАРИАНТЫ ИЗМЕНЕНИЯ ЗАПРОСА ДЛЯ РАЗНЫХ РЕЗУЛЬТАТОВ

-- ============================================================
-- ВАРИАНТ 1: Показать ВСЕХ пассажиров (даже с 1 бронированием)
-- Изменение: убрать фильтр WHERE > 1
-- ============================================================

-- Максимальное количество бронирований для ВСЕХ пассажиров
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
-- УБРАЛИ СТРОКУ: WHERE GREATEST(...) > 1
ORDER BY max_bookings_any_interval DESC, last_name, first_name;


-- ============================================================
-- ВАРИАНТ 2: Показать только пассажиров с максимальным количеством >= 3
-- Изменение: изменить условие WHERE > 1 на WHERE >= 3
-- ============================================================

-- Максимальное количество бронирований для пассажиров с минимум 3 бронированиями в интервале
-- (используем тот же запрос, но меняем строку 133-138 на):
-- WHERE GREATEST(...) >= 3


-- ============================================================
-- ВАРИАНТ 3: Изменить интервал скользящего окна (30 дней на 14 дней)
-- Изменение: изменить INTERVAL '30 days' на INTERVAL '14 days'
-- ============================================================

-- Скользящее окно 14 дней вместо 30
-- В CTE sliding_30days (строка 101) изменить:
-- RANGE BETWEEN INTERVAL '14 days' PRECEDING AND CURRENT ROW


-- ============================================================
-- ВАРИАНТ 4: Добавить общее количество бронирований каждого пассажира
-- Изменение: добавить COUNT в aggregated_max
-- ============================================================

-- Добавить в aggregated_max CTE:
-- (SELECT COUNT(*) FROM "bookings" b WHERE b.passengers_id = p.passengers_id) AS total_bookings
-- 
-- И в финальный SELECT добавить:
-- total_bookings


-- ============================================================
-- ВАРИАНТ 5: Показать только максимальное значение за день
-- Упрощение: оставить только daily_bookings
-- ============================================================

SELECT
  p.passengers_id,
  p.first_name,
  p.last_name,
  MAX(COUNT(*)) OVER (PARTITION BY p.passengers_id) AS max_bookings_per_day
FROM "passengers" p
JOIN "bookings" b ON b.passengers_id = p.passengers_id
GROUP BY p.passengers_id, p.first_name, p.last_name, DATE(b.created_date)
HAVING MAX(COUNT(*)) OVER (PARTITION BY p.passengers_id) > 1
ORDER BY max_bookings_per_day DESC;


-- ============================================================
-- ВАРИАНТ 6: Показать пассажиров с конкретным интервалом
-- Например, только тех, у кого максимум за неделю
-- ============================================================

-- В финальном SELECT добавить фильтр:
-- WHERE max_bookings_per_week = GREATEST(...)
-- Это покажет только тех, у кого максимальное значение приходится на недельный интервал

