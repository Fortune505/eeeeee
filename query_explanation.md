# Подробное объяснение запроса: Максимальное количество бронирований за интервал времени

## Структура запроса

Запрос использует **CTE (Common Table Expressions)** - временные именованные результаты, которые можно использовать в основном запросе. Это как создать несколько промежуточных таблиц по шагам.

---

## Часть 1: CTE `daily_bookings` (строки 67-75)

```sql
WITH daily_bookings AS (
```
**Строка 67**: `WITH daily_bookings AS` - начинаем создавать первую временную таблицу с именем `daily_bookings`. Она будет содержать подсчет бронирований по дням.

```sql
  SELECT
    p.passengers_id,
```
**Строка 68-69**: `SELECT p.passengers_id` - выбираем ID пассажира из таблицы `passengers` (псевдоним `p`).

```sql
    DATE(b.created_date) AS booking_date,
```
**Строка 70**: `DATE(b.created_date)` - преобразуем дату и время бронирования в только дату (убираем время). Например, '2025-06-01 14:30:00' становится '2025-06-01'. `AS booking_date` - даем этому полю имя `booking_date`.

```sql
    COUNT(*) AS bookings_per_day
```
**Строка 71**: `COUNT(*)` - считаем количество строк (бронирований) для каждой комбинации пассажира и даты. `AS bookings_per_day` - называем результат "бронирований за день".

```sql
  FROM "passengers" p
```
**Строка 72**: `FROM "passengers" p` - основная таблица, из которой берем данные. `p` - короткий псевдоним для удобства.

```sql
  JOIN "bookings" b ON b.passengers_id = p.passengers_id
```
**Строка 73**: `JOIN "bookings" b` - соединяем таблицу бронирований. `ON b.passengers_id = p.passengers_id` - условие соединения: ID пассажира в бронированиях должен совпадать с ID в таблице пассажиров.

```sql
  GROUP BY p.passengers_id, DATE(b.created_date)
```
**Строка 74**: `GROUP BY` - группируем данные. Для каждой уникальной комбинации пассажира и даты считаем отдельно. Например, если пассажир сделал 3 бронирования 1 июня и 2 бронирования 5 июня, получим две строки: для 1 июня (3) и для 5 июня (2).

```sql
),
```
**Строка 75**: Запятая означает, что следующие CTE продолжают блок `WITH`.

---

## Часть 2: CTE `weekly_bookings` (строки 76-84)

```sql
weekly_bookings AS (
```
**Строка 76**: Создаем вторую временную таблицу для подсчета бронирований по неделям.

```sql
  SELECT
    p.passengers_id,
    DATE_TRUNC('week', b.created_date) AS week_start,
```
**Строка 77-79**: `DATE_TRUNC('week', b.created_date)` - обрезает дату до начала недели (обычно понедельник). Например, 3 июня 2025 (среда) становится 1 июня 2025 (понедельник той же недели). `AS week_start` - начало недели.

```sql
    COUNT(*) AS bookings_per_week
```
**Строка 80**: Считаем количество бронирований за каждую неделю.

```sql
  FROM "passengers" p
  JOIN "bookings" b ON b.passengers_id = p.passengers_id
  GROUP BY p.passengers_id, DATE_TRUNC('week', b.created_date)
```
**Строки 81-83**: Аналогично первой части, но группируем по неделям, а не по дням.

```sql
),
```
**Строка 84**: Продолжаем список CTE.

---

## Часть 3: CTE `monthly_bookings` (строки 85-93)

```sql
monthly_bookings AS (
```
**Строка 85**: Третья временная таблица для подсчета по месяцам.

```sql
  SELECT
    p.passengers_id,
    DATE_TRUNC('month', b.created_date) AS month_start,
```
**Строка 86-88**: `DATE_TRUNC('month', b.created_date)` - обрезает до первого дня месяца. Например, 15 июня 2025 становится 1 июня 2025.

```sql
    COUNT(*) AS bookings_per_month
```
**Строка 89**: Считаем бронирования за каждый месяц.

```sql
  FROM "passengers" p
  JOIN "bookings" b ON b.passengers_id = p.passengers_id
  GROUP BY p.passengers_id, DATE_TRUNC('month', b.created_date)
```
**Строки 90-92**: Группировка по месяцам.

```sql
),
```
**Строка 93**: Продолжаем CTE.

---

## Часть 4: CTE `sliding_30days` (строки 94-105)

```sql
sliding_30days AS (
```
**Строка 94**: Четвертая временная таблица для скользящего окна 30 дней.

```sql
  SELECT
    p.passengers_id,
    b.created_date::date AS booking_date,
```
**Строка 95-97**: `b.created_date::date` - преобразование типа (как `DATE()`). `::date` - синтаксис PostgreSQL для приведения типа.

```sql
    COUNT(*) OVER (
```
**Строка 98**: `COUNT(*) OVER` - оконная функция. Считает не по группам, а в "окне" (скользящем диапазоне) для каждой строки.

```sql
      PARTITION BY p.passengers_id 
```
**Строка 99**: `PARTITION BY` - разделяет данные по пассажирам. Окно считается отдельно для каждого пассажира.

```sql
      ORDER BY b.created_date::date 
```
**Строка 100**: `ORDER BY` - сортирует бронирования по дате внутри окна каждого пассажира.

```sql
      RANGE BETWEEN INTERVAL '30 days' PRECEDING AND CURRENT ROW
```
**Строка 101**: `RANGE BETWEEN ... AND CURRENT ROW` - определяет размер окна:
- `INTERVAL '30 days' PRECEDING` - от 30 дней назад от текущей строки
- `CURRENT ROW` - до текущей строки включительно

**Пример**: Если бронирование было 15 июня, окно включает все бронирования с 16 мая по 15 июня включительно.

```sql
    ) AS bookings_in_30days
```
**Строка 102**: Результат - количество бронирований в скользящем окне 30 дней.

```sql
  FROM "passengers" p
  JOIN "bookings" b ON b.passengers_id = p.passengers_id
```
**Строки 103-104**: Соединение таблиц (как в предыдущих CTE).

```sql
),
```
**Строка 105**: Заканчиваем список CTE.

---

## Часть 5: CTE `aggregated_max` (строки 106-117)

```sql
aggregated_max AS (
```
**Строка 106**: Пятая временная таблица. Объединяет все предыдущие и находит максимумы.

```sql
  SELECT
    p.passengers_id,
    p.first_name,
    p.last_name,
```
**Строка 107-110**: Берем основные данные о пассажире: ID, имя, фамилию.

```sql
    COALESCE((SELECT MAX(bookings_per_day) FROM daily_bookings WHERE passengers_id = p.passengers_id), 0) AS max_bookings_per_day,
```
**Строка 111**: Сложная конструкция:
- `(SELECT MAX(bookings_per_day) FROM daily_bookings WHERE passengers_id = p.passengers_id)` - подзапрос. Из `daily_bookings` берет максимальное значение `bookings_per_day` для текущего пассажира.
- `COALESCE(..., 0)` - если результат NULL (нет бронирований), возвращает 0 вместо NULL.
- `AS max_bookings_per_day` - название колонки.

**Пример**: Если пассажир делал 3 бронирования в один день и 2 в другой, `MAX` вернет 3.

```sql
    COALESCE((SELECT MAX(bookings_per_week) FROM weekly_bookings WHERE passengers_id = p.passengers_id), 0) AS max_bookings_per_week,
```
**Строка 112**: Аналогично для недель - максимальное количество бронирований за любую неделю.

```sql
    COALESCE((SELECT MAX(bookings_per_month) FROM monthly_bookings WHERE passengers_id = p.passengers_id), 0) AS max_bookings_per_month,
```
**Строка 113**: Максимум за любой месяц.

```sql
    COALESCE((SELECT MAX(bookings_in_30days) FROM sliding_30days WHERE passengers_id = p.passengers_id), 0) AS max_bookings_30days
```
**Строка 114**: Максимум в скользящем окне 30 дней.

```sql
  FROM "passengers" p
```
**Строка 115**: Основная таблица пассажиров.

```sql
  WHERE EXISTS (SELECT 1 FROM "bookings" b WHERE b.passengers_id = p.passengers_id)
```
**Строка 116**: `WHERE EXISTS` - фильтрует только тех пассажиров, у которых есть хотя бы одно бронирование. `SELECT 1` - просто проверка существования, без выборки данных.

```sql
)
```
**Строка 117**: Заканчиваем CTE `aggregated_max`.

---

## Часть 6: Основной SELECT (строки 118-139)

```sql
SELECT
  passengers_id,
  first_name,
  last_name,
  max_bookings_per_day,
  max_bookings_per_week,
  max_bookings_per_month,
  max_bookings_30days,
```
**Строки 118-125**: Выбираем все колонки из `aggregated_max`: данные пассажира и все максимальные значения по интервалам.

```sql
  GREATEST(
    max_bookings_per_day,
    max_bookings_per_week,
    max_bookings_per_month,
    max_bookings_30days
  ) AS max_bookings_any_interval
```
**Строки 126-131**: `GREATEST(...)` - функция PostgreSQL, возвращающая максимальное значение из списка. Находим самое большое значение среди всех четырех интервалов.

**Пример**: Если максимум за день = 3, за неделю = 5, за месяц = 8, за 30 дней = 6, то `GREATEST` вернет 8.

```sql
FROM aggregated_max
```
**Строка 132**: Извлекаем данные из последней временной таблицы `aggregated_max`.

```sql
WHERE GREATEST(
  max_bookings_per_day,
  max_bookings_per_week,
  max_bookings_per_month,
  max_bookings_30days
) > 1
```
**Строки 133-138**: `WHERE` фильтрует результаты. Показываем только пассажиров, у которых максимальное количество бронирований за любой интервал больше 1 (то есть минимум 2 бронирования в каком-то интервале).

```sql
ORDER BY max_bookings_any_interval DESC, last_name, first_name;
```
**Строка 139**: `ORDER BY` - сортировка:
- `max_bookings_any_interval DESC` - сначала по максимальному количеству (от большего к меньшему)
- `last_name, first_name` - затем по фамилии и имени (по алфавиту)

---

## Итог

Запрос находит пассажиров, которые делали больше одного бронирования в каком-либо временном интервале (день, неделя, месяц или скользящее окно 30 дней), и показывает для каждого пассажира:
- Максимальное количество бронирований за день
- Максимальное количество бронирований за неделю
- Максимальное количество бронирований за месяц
- Максимальное количество бронирований в скользящем окне 30 дней
- Общий максимум среди всех интервалов

Результаты сортируются по общему максимуму (от большего к меньшему).

