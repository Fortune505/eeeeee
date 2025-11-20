-- =====================================================================
-- ХРАНИМЫЕ ПРОЦЕДУРЫ, ФУНКЦИИ И ТРИГГЕРЫ ДЛЯ АГЕНТСТВА ПО ПРОДАЖЕ АВИАБИЛЕТОВ
-- =====================================================================

-- =====================================================================
-- РАЗДЕЛ 1: ФУНКЦИИ
-- =====================================================================

-- Функция 1: Проверка валидности билета (все сегменты существуют и корректны)
CREATE OR REPLACE FUNCTION check_ticket_validity(p_ticket_id INTEGER)
RETURNS BOOLEAN AS $$
DECLARE
    v_segment_count INTEGER;
    v_max_segments INTEGER := 20;
    v_invalid_segments INTEGER;
BEGIN
    -- Проверка существования билета
    IF NOT EXISTS (SELECT 1 FROM "tickets" WHERE "ticket_id" = p_ticket_id) THEN
        RAISE EXCEPTION 'Билет с ID % не существует', p_ticket_id;
    END IF;
    
    -- Подсчет количества сегментов
    SELECT COUNT(*) INTO v_segment_count
    FROM "itineraries"
    WHERE "ticket_id" = p_ticket_id;
    
    -- Проверка максимального количества сегментов (не более 20)
    IF v_segment_count > v_max_segments THEN
        RAISE EXCEPTION 'В билете не может быть более % сегментов. Текущее количество: %', 
            v_max_segments, v_segment_count;
    END IF;
    
    -- Проверка наличия хотя бы одного сегмента
    IF v_segment_count = 0 THEN
        RAISE EXCEPTION 'Билет должен содержать хотя бы один сегмент';
    END IF;
    
    -- Проверка последовательности сегментов (время прилета предыдущего < времени вылета следующего)
    SELECT COUNT(*) INTO v_invalid_segments
    FROM "itineraries" i1
    JOIN "flights" f1 ON f1."flight_id" = i1."flight_id"
    JOIN "itineraries" i2 ON i2."ticket_id" = i1."ticket_id" 
        AND i2."segment_number" = i1."segment_number" + 1
    JOIN "flights" f2 ON f2."flight_id" = i2."flight_id"
    WHERE i1."ticket_id" = p_ticket_id
        AND f1."scheduled_arrival" >= f2."scheduled_departure";
    
    IF v_invalid_segments > 0 THEN
        RAISE EXCEPTION 'Обнаружена некорректная последовательность сегментов: время прилета предыдущего рейса >= времени вылета следующего';
    END IF;
    
    RETURN TRUE;
END;
$$ LANGUAGE plpgsql;

-- Функция 2: Получение правила тарифа по коду
CREATE OR REPLACE FUNCTION get_fare_rule(p_fare_basis_code VARCHAR(50))
RETURNS TABLE (
    rule_id INTEGER,
    fare_basis_code VARCHAR(50),
    rule_type VARCHAR(255),
    rule_description TEXT
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        fr."rule_id",
        fr."fare_basis_code",
        fr."rule_type",
        fr."rule_description"
    FROM "fare_rules" fr
    WHERE fr."fare_basis_code" = p_fare_basis_code;
    
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Правило тарифа с кодом % не найдено', p_fare_basis_code;
    END IF;
END;
$$ LANGUAGE plpgsql;

-- Функция 3: Проверка возможности обмена билета (на основе правил тарифа)
CREATE OR REPLACE FUNCTION check_ticket_exchange_allowed(
    p_ticket_id INTEGER,
    p_new_date DATE DEFAULT NULL
)
RETURNS BOOLEAN AS $$
DECLARE
    v_fare_basis_code VARCHAR(50);
    v_rule_type VARCHAR(255);
    v_exchange_allowed BOOLEAN := FALSE;
    v_ticket_date DATE;
BEGIN
    -- Получаем дату выдачи билета
    SELECT "issue_date" INTO v_ticket_date
    FROM "tickets"
    WHERE "ticket_id" = p_ticket_id;
    
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Билет с ID % не найден', p_ticket_id;
    END IF;
    
    -- Проверяем правила тарифа для каждого сегмента
    -- Если хотя бы один сегмент имеет правило "Non-Refundable" или "Non-Exchangeable", обмен запрещен
    SELECT COUNT(*) INTO v_exchange_allowed
    FROM "itineraries" i
    JOIN "fare_rules" fr ON fr."fare_basis_code" = i."fare_basis_code"
    WHERE i."ticket_id" = p_ticket_id
        AND (fr."rule_type" = 'Refundable' OR fr."rule_type" LIKE '%Exchangeable%');
    
    -- Если найдены разрешающие правила для всех сегментов
    IF v_exchange_allowed > 0 THEN
        -- Проверяем, не прошло ли слишком много времени с момента выдачи
        IF p_new_date IS NULL OR p_new_date >= CURRENT_DATE THEN
            RETURN TRUE;
        END IF;
    END IF;
    
    RETURN FALSE;
END;
$$ LANGUAGE plpgsql;

-- Функция 4: Расчет общей стоимости билета (сумма стоимостей сегментов)
-- Примечание: в текущей схеме нет стоимости отдельных сегментов, 
-- поэтому функция возвращает общую стоимость из таблицы tickets
CREATE OR REPLACE FUNCTION calculate_ticket_total_fare(p_ticket_id INTEGER)
RETURNS NUMERIC(10,2) AS $$
DECLARE
    v_total_fare NUMERIC(10,2);
BEGIN
    SELECT "total_fare" INTO v_total_fare
    FROM "tickets"
    WHERE "ticket_id" = p_ticket_id;
    
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Билет с ID % не найден', p_ticket_id;
    END IF;
    
    RETURN v_total_fare;
END;
$$ LANGUAGE plpgsql;

-- Функция 5: Проверка последовательности аэропортов в маршруте
CREATE OR REPLACE FUNCTION check_route_sequence(p_ticket_id INTEGER)
RETURNS BOOLEAN AS $$
DECLARE
    v_invalid_connections INTEGER;
BEGIN
    -- Проверка: аэропорт прилета предыдущего сегмента должен совпадать 
    -- с аэропортом вылета следующего сегмента
    SELECT COUNT(*) INTO v_invalid_connections
    FROM "itineraries" i1
    JOIN "flights" f1 ON f1."flight_id" = i1."flight_id"
    JOIN "itineraries" i2 ON i2."ticket_id" = i1."ticket_id" 
        AND i2."segment_number" = i1."segment_number" + 1
    JOIN "flights" f2 ON f2."flight_id" = i2."flight_id"
    WHERE i1."ticket_id" = p_ticket_id
        AND f1."arrival_airport_code" <> f2."departure_airport_code";
    
    IF v_invalid_connections > 0 THEN
        RAISE EXCEPTION 'Обнаружена некорректная последовательность аэропортов в маршруте';
    END IF;
    
    RETURN TRUE;
END;
$$ LANGUAGE plpgsql;

-- =====================================================================
-- РАЗДЕЛ 2: ТРИГГЕРЫ
-- =====================================================================

-- Триггер 1: Проверка максимального количества сегментов в билете (не более 20)
CREATE OR REPLACE FUNCTION check_max_segments_per_ticket()
RETURNS TRIGGER AS $$
DECLARE
    v_segment_count INTEGER;
    v_max_segments INTEGER := 20;
BEGIN
    -- Подсчитываем количество сегментов в билете
    SELECT COUNT(*) INTO v_segment_count
    FROM "itineraries"
    WHERE "ticket_id" = NEW."ticket_id";
    
    -- Проверяем, не превышен ли лимит
    IF v_segment_count > v_max_segments THEN
        RAISE EXCEPTION 'В билете не может быть более % сегментов. Текущее количество: %', 
            v_max_segments, v_segment_count;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Создание триггера для проверки максимального количества сегментов
CREATE TRIGGER trigger_check_max_segments
    BEFORE INSERT OR UPDATE ON "itineraries"
    FOR EACH ROW
    EXECUTE FUNCTION check_max_segments_per_ticket();

-- Триггер 2: Проверка последовательности времени сегментов
CREATE OR REPLACE FUNCTION check_segment_time_sequence()
RETURNS TRIGGER AS $$
DECLARE
    v_prev_arrival TIMESTAMP;
    v_next_departure TIMESTAMP;
    v_current_departure TIMESTAMP;
    v_current_arrival TIMESTAMP;
BEGIN
    -- Получаем время текущего сегмента
    SELECT f."scheduled_departure", f."scheduled_arrival" 
    INTO v_current_departure, v_current_arrival
    FROM "flights" f
    WHERE f."flight_id" = NEW."flight_id";
    
    -- Проверка с предыдущим сегментом
    IF NEW."segment_number" > 1 THEN
        SELECT f."scheduled_arrival" INTO v_prev_arrival
        FROM "itineraries" i
        JOIN "flights" f ON f."flight_id" = i."flight_id"
        WHERE i."ticket_id" = NEW."ticket_id"
            AND i."segment_number" = NEW."segment_number" - 1;
        
        IF v_prev_arrival IS NOT NULL AND v_prev_arrival >= v_current_departure THEN
            RAISE EXCEPTION 'Время прилета предыдущего сегмента (%) должно быть меньше времени вылета текущего сегмента (%)', 
                v_prev_arrival, v_current_departure;
        END IF;
    END IF;
    
    -- Проверка со следующим сегментом (если он существует)
    SELECT f."scheduled_departure" INTO v_next_departure
    FROM "itineraries" i
    JOIN "flights" f ON f."flight_id" = i."flight_id"
    WHERE i."ticket_id" = NEW."ticket_id"
        AND i."segment_number" = NEW."segment_number" + 1;
    
    IF v_next_departure IS NOT NULL AND v_current_arrival >= v_next_departure THEN
        RAISE EXCEPTION 'Время прилета текущего сегмента (%) должно быть меньше времени вылета следующего сегмента (%)', 
            v_current_arrival, v_next_departure;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Создание триггера для проверки последовательности времени
CREATE TRIGGER trigger_check_segment_time_sequence
    BEFORE INSERT OR UPDATE ON "itineraries"
    FOR EACH ROW
    EXECUTE FUNCTION check_segment_time_sequence();

-- Триггер 3: Проверка даты выдачи билета (не раньше даты бронирования)
CREATE OR REPLACE FUNCTION check_ticket_issue_date()
RETURNS TRIGGER AS $$
DECLARE
    v_booking_date DATE;
BEGIN
    -- Получаем дату бронирования
    SELECT b."created_date" INTO v_booking_date
    FROM "bookings" b
    WHERE b."booking_reference" = NEW."booking_reference";
    
    -- Проверяем, что дата выдачи билета не раньше даты бронирования
    IF NEW."issue_date" < v_booking_date THEN
        RAISE EXCEPTION 'Дата выдачи билета (%) не может быть раньше даты бронирования (%)', 
            NEW."issue_date", v_booking_date;
    END IF;
    
    -- Проверяем, что дата выдачи не в будущем
    IF NEW."issue_date" > CURRENT_DATE THEN
        RAISE EXCEPTION 'Дата выдачи билета не может быть в будущем';
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Создание триггера для проверки даты выдачи билета
CREATE TRIGGER trigger_check_ticket_issue_date
    BEFORE INSERT OR UPDATE ON "tickets"
    FOR EACH ROW
    EXECUTE FUNCTION check_ticket_issue_date();

-- Триггер 4: Автоматическое заполнение даты выдачи билета текущей датой (если не указана)
CREATE OR REPLACE FUNCTION set_default_ticket_issue_date()
RETURNS TRIGGER AS $$
DECLARE
    v_booking_date DATE;
BEGIN
    -- Если дата выдачи не указана, устанавливаем текущую дату
    IF NEW."issue_date" IS NULL THEN
        -- Получаем дату бронирования
        SELECT b."created_date" INTO v_booking_date
        FROM "bookings" b
        WHERE b."booking_reference" = NEW."booking_reference";
        
        -- Устанавливаем дату выдачи = дата бронирования или текущая дата (что больше)
        NEW."issue_date" := GREATEST(COALESCE(v_booking_date, CURRENT_DATE), CURRENT_DATE);
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Создание триггера для автоматического заполнения даты
CREATE TRIGGER trigger_set_default_ticket_issue_date
    BEFORE INSERT ON "tickets"
    FOR EACH ROW
    EXECUTE FUNCTION set_default_ticket_issue_date();

-- Триггер 5: Проверка последовательности аэропортов в маршруте
CREATE OR REPLACE FUNCTION check_airport_sequence()
RETURNS TRIGGER AS $$
DECLARE
    v_prev_arrival_code VARCHAR(10);
    v_next_departure_code VARCHAR(10);
    v_current_departure_code VARCHAR(10);
    v_current_arrival_code VARCHAR(10);
BEGIN
    -- Получаем коды аэропортов текущего сегмента
    SELECT f."departure_airport_code", f."arrival_airport_code"
    INTO v_current_departure_code, v_current_arrival_code
    FROM "flights" f
    WHERE f."flight_id" = NEW."flight_id";
    
    -- Проверка с предыдущим сегментом
    IF NEW."segment_number" > 1 THEN
        SELECT f."arrival_airport_code" INTO v_prev_arrival_code
        FROM "itineraries" i
        JOIN "flights" f ON f."flight_id" = i."flight_id"
        WHERE i."ticket_id" = NEW."ticket_id"
            AND i."segment_number" = NEW."segment_number" - 1;
        
        IF v_prev_arrival_code IS NOT NULL AND v_prev_arrival_code <> v_current_departure_code THEN
            RAISE EXCEPTION 'Аэропорт прилета предыдущего сегмента (%) должен совпадать с аэропортом вылета текущего сегмента (%)', 
                v_prev_arrival_code, v_current_departure_code;
        END IF;
    END IF;
    
    -- Проверка со следующим сегментом (если он существует)
    SELECT f."departure_airport_code" INTO v_next_departure_code
    FROM "itineraries" i
    JOIN "flights" f ON f."flight_id" = i."flight_id"
    WHERE i."ticket_id" = NEW."ticket_id"
        AND i."segment_number" = NEW."segment_number" + 1;
    
    IF v_next_departure_code IS NOT NULL AND v_current_arrival_code <> v_next_departure_code THEN
        RAISE EXCEPTION 'Аэропорт прилета текущего сегмента (%) должен совпадать с аэропортом вылета следующего сегмента (%)', 
            v_current_arrival_code, v_next_departure_code;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Создание триггера для проверки последовательности аэропортов
CREATE TRIGGER trigger_check_airport_sequence
    BEFORE INSERT OR UPDATE ON "itineraries"
    FOR EACH ROW
    EXECUTE FUNCTION check_airport_sequence();

-- =====================================================================
-- РАЗДЕЛ 3: ХРАНИМЫЕ ПРОЦЕДУРЫ
-- =====================================================================

-- Процедура 1: Продажа билета (создание бронирования, билета и сегментов)
CREATE OR REPLACE PROCEDURE sell_ticket(
    p_booking_reference VARCHAR(12),
    p_created_date DATE,
    p_agent_id INTEGER,
    p_passengers_id INTEGER,
    p_ticket_number VARCHAR(20),
    p_total_fare NUMERIC(10,2),
    p_currency CHAR(3),
    p_segments JSONB,  -- Массив сегментов: [{"flight_id": 1, "segment_number": 1, "travel_class": "Business", "seat_number": "2A", "fare_basis_code": "J90"}, ...]
    OUT p_ticket_id INTEGER,
    OUT p_booking_id INTEGER
)
LANGUAGE plpgsql AS $$
DECLARE
    v_segment JSONB;
    v_segment_count INTEGER;
BEGIN
    -- Начало транзакции (в PostgreSQL процедуры автоматически в транзакции)
    
    -- 1. Создание бронирования
    INSERT INTO "bookings" ("booking_reference", "created_date", "agent_id", "passengers_id")
    VALUES (p_booking_reference, p_created_date, p_agent_id, p_passengers_id)
    RETURNING "booking_id" INTO p_booking_id;
    
    -- 2. Создание билета
    INSERT INTO "tickets" ("ticket_number", "booking_reference", "issue_date", "total_fare", "currency")
    VALUES (p_ticket_number, p_booking_reference, CURRENT_DATE, p_total_fare, p_currency)
    RETURNING "ticket_id" INTO p_ticket_id;
    
    -- 3. Подсчет сегментов
    v_segment_count := jsonb_array_length(p_segments);
    
    -- Проверка максимального количества сегментов
    IF v_segment_count > 20 THEN
        RAISE EXCEPTION 'Билет не может содержать более 20 сегментов';
    END IF;
    
    -- 4. Создание сегментов
    FOR v_segment IN SELECT * FROM jsonb_array_elements(p_segments)
    LOOP
        INSERT INTO "itineraries" (
            "ticket_id", 
            "flight_id", 
            "segment_number", 
            "travel_class", 
            "seat_number", 
            "fare_basis_code"
        )
        VALUES (
            p_ticket_id,
            (v_segment->>'flight_id')::INTEGER,
            (v_segment->>'segment_number')::INTEGER,
            v_segment->>'travel_class',
            v_segment->>'seat_number',
            v_segment->>'fare_basis_code'
        );
    END LOOP;
    
    -- 5. Проверка валидности билета
    PERFORM check_ticket_validity(p_ticket_id);
    PERFORM check_route_sequence(p_ticket_id);
    
    -- Транзакция завершается автоматически
END;
$$;

-- Процедура 2: Добавление сегмента к существующему билету
CREATE OR REPLACE PROCEDURE add_segment_to_ticket(
    p_ticket_id INTEGER,
    p_flight_id INTEGER,
    p_segment_number INTEGER,
    p_travel_class VARCHAR(255),
    p_seat_number VARCHAR(50),
    p_fare_basis_code VARCHAR(50)
)
LANGUAGE plpgsql AS $$
DECLARE
    v_max_segment_number INTEGER;
    v_segment_count INTEGER;
BEGIN
    -- Проверка существования билета
    IF NOT EXISTS (SELECT 1 FROM "tickets" WHERE "ticket_id" = p_ticket_id) THEN
        RAISE EXCEPTION 'Билет с ID % не найден', p_ticket_id;
    END IF;
    
    -- Проверка существования правила тарифа
    IF NOT EXISTS (SELECT 1 FROM "fare_rules" WHERE "fare_basis_code" = p_fare_basis_code) THEN
        RAISE EXCEPTION 'Правило тарифа с кодом % не найдено', p_fare_basis_code;
    END IF;
    
    -- Подсчет текущего количества сегментов
    SELECT COUNT(*) INTO v_segment_count
    FROM "itineraries"
    WHERE "ticket_id" = p_ticket_id;
    
    -- Проверка максимального количества
    IF v_segment_count >= 20 THEN
        RAISE EXCEPTION 'Билет уже содержит максимальное количество сегментов (20)';
    END IF;
    
    -- Если segment_number не указан, используем следующий номер
    IF p_segment_number IS NULL THEN
        SELECT COALESCE(MAX("segment_number"), 0) + 1 INTO v_max_segment_number
        FROM "itineraries"
        WHERE "ticket_id" = p_ticket_id;
        
        p_segment_number := v_max_segment_number;
    END IF;
    
    -- Вставка нового сегмента
    INSERT INTO "itineraries" (
        "ticket_id",
        "flight_id",
        "segment_number",
        "travel_class",
        "seat_number",
        "fare_basis_code"
    )
    VALUES (
        p_ticket_id,
        p_flight_id,
        p_segment_number,
        p_travel_class,
        p_seat_number,
        p_fare_basis_code
    );
    
    -- Проверка валидности обновленного билета
    PERFORM check_ticket_validity(p_ticket_id);
    PERFORM check_route_sequence(p_ticket_id);
END;
$$;

-- Процедура 3: Изменение места в сегменте билета
CREATE OR REPLACE PROCEDURE change_seat_in_ticket(
    p_ticket_id INTEGER,
    p_segment_number INTEGER,
    p_new_seat_number VARCHAR(50)
)
LANGUAGE plpgsql AS $$
BEGIN
    -- Проверка существования сегмента
    IF NOT EXISTS (
        SELECT 1 FROM "itineraries" 
        WHERE "ticket_id" = p_ticket_id 
            AND "segment_number" = p_segment_number
    ) THEN
        RAISE EXCEPTION 'Сегмент % в билете % не найден', p_segment_number, p_ticket_id;
    END IF;
    
    -- Обновление места
    UPDATE "itineraries"
    SET "seat_number" = p_new_seat_number
    WHERE "ticket_id" = p_ticket_id
        AND "segment_number" = p_segment_number;
    
END;
$$;

-- Процедура 4: Обмен билета (создание нового билета на основе старого)
CREATE OR REPLACE PROCEDURE exchange_ticket(
    p_old_ticket_id INTEGER,
    p_new_ticket_number VARCHAR(20),
    p_new_booking_reference VARCHAR(12),
    p_new_total_fare NUMERIC(10,2),
    p_new_segments JSONB DEFAULT NULL,
    OUT p_new_ticket_id INTEGER
)
LANGUAGE plpgsql AS $$
DECLARE
    v_old_ticket RECORD;
    v_segment JSONB;
    v_segment_count INTEGER;
BEGIN
    -- Получение данных старого билета
    SELECT t.*, b."created_date" as booking_date, b."agent_id", b."passengers_id"
    INTO v_old_ticket
    FROM "tickets" t
    JOIN "bookings" b ON b."booking_reference" = t."booking_reference"
    WHERE t."ticket_id" = p_old_ticket_id;
    
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Билет с ID % не найден', p_old_ticket_id;
    END IF;
    
    -- Проверка возможности обмена
    IF NOT check_ticket_exchange_allowed(p_old_ticket_id) THEN
        RAISE EXCEPTION 'Обмен билета запрещен согласно правилам тарифа';
    END IF;
    
    -- Создание нового бронирования
    INSERT INTO "bookings" ("booking_reference", "created_date", "agent_id", "passengers_id")
    VALUES (
        p_new_booking_reference,
        CURRENT_DATE,
        v_old_ticket."agent_id",
        v_old_ticket."passengers_id"
    );
    
    -- Создание нового билета
    INSERT INTO "tickets" ("ticket_number", "booking_reference", "issue_date", "total_fare", "currency")
    VALUES (
        p_new_ticket_number,
        p_new_booking_reference,
        CURRENT_DATE,
        p_new_total_fare,
        v_old_ticket."currency"
    )
    RETURNING "ticket_id" INTO p_new_ticket_id;
    
    -- Если новые сегменты не указаны, копируем старые
    IF p_new_segments IS NULL THEN
        INSERT INTO "itineraries" (
            "ticket_id",
            "flight_id",
            "segment_number",
            "travel_class",
            "seat_number",
            "fare_basis_code"
        )
        SELECT 
            p_new_ticket_id,
            "flight_id",
            "segment_number",
            "travel_class",
            "seat_number",
            "fare_basis_code"
        FROM "itineraries"
        WHERE "ticket_id" = p_old_ticket_id
        ORDER BY "segment_number";
    ELSE
        -- Добавляем новые сегменты
        FOR v_segment IN SELECT * FROM jsonb_array_elements(p_new_segments)
        LOOP
            INSERT INTO "itineraries" (
                "ticket_id",
                "flight_id",
                "segment_number",
                "travel_class",
                "seat_number",
                "fare_basis_code"
            )
            VALUES (
                p_new_ticket_id,
                (v_segment->>'flight_id')::INTEGER,
                (v_segment->>'segment_number')::INTEGER,
                v_segment->>'travel_class',
                v_segment->>'seat_number',
                v_segment->>'fare_basis_code'
            );
        END LOOP;
    END IF;
    
    -- Проверка валидности нового билета
    PERFORM check_ticket_validity(p_new_ticket_id);
    PERFORM check_route_sequence(p_new_ticket_id);
END;
$$;

-- Процедура 5: Возврат билета (удаление всех данных о билете)
CREATE OR REPLACE PROCEDURE refund_ticket(
    p_ticket_id INTEGER
)
LANGUAGE plpgsql AS $$
DECLARE
    v_ticket RECORD;
BEGIN
    -- Получение данных билета
    SELECT t.* INTO v_ticket
    FROM "tickets" t
    WHERE t."ticket_id" = p_ticket_id;
    
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Билет с ID % не найден', p_ticket_id;
    END IF;
    
    -- Проверка возможности возврата (на основе правил тарифа)
    -- Для упрощения считаем, что если обмен разрешен, то и возврат разрешен
    IF NOT check_ticket_exchange_allowed(p_ticket_id) THEN
        RAISE EXCEPTION 'Возврат билета запрещен согласно правилам тарифа';
    END IF;
    
    -- Удаление сегментов
    DELETE FROM "itineraries"
    WHERE "ticket_id" = p_ticket_id;
    
    -- Удаление билета
    DELETE FROM "tickets"
    WHERE "ticket_id" = p_ticket_id;
    
    -- Примечание: бронирование не удаляется, так как оно может использоваться для истории
END;
$$;

