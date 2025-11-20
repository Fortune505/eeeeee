CREATE TABLE IF NOT EXISTS "airlines" (
  "airline_code" varchar(10) PRIMARY KEY,
  "airline_name" varchar(255) NOT NULL,
  "alliance" varchar(255)
);

CREATE TABLE IF NOT EXISTS "airports" (
  "airport_code" varchar(10) PRIMARY KEY,
  "airport_name" varchar(255) NOT NULL,
  "city" varchar(255) NOT NULL,
  "country" varchar(255) NOT NULL
);

CREATE TABLE IF NOT EXISTS "passengers" (
  "passengers_id" serial PRIMARY KEY,
  "first_name" varchar(255) NOT NULL,
  "last_name" varchar(255) NOT NULL,
  "date_of_birth" date NOT NULL,
  "document_number" varchar(50) NOT NULL,
  "email" varchar(255) NOT NULL,
  "phone" varchar(25) NOT NULL,
  CONSTRAINT "passengers_document_number_unique" UNIQUE ("document_number"),
  CONSTRAINT "passengers_email_unique" UNIQUE ("email"),
  CONSTRAINT "passengers_phone_unique" UNIQUE ("phone"),
  CONSTRAINT "passengers_phone_not_empty" CHECK (length(trim("phone")) > 0)
);

CREATE TABLE IF NOT EXISTS "agents" (
  "agent_id" serial PRIMARY KEY,
  "login" varchar(255) NOT NULL UNIQUE,
  "first_name" varchar(255) NOT NULL,
  "last_name" varchar(255) NOT NULL,
  "position" varchar(255) NOT NULL
);

CREATE TABLE IF NOT EXISTS "flights" (
  "flight_id" serial PRIMARY KEY,
  "flight_number" varchar(20) NOT NULL,
  "airline_code" varchar(10) NOT NULL,
  "departure_airport_code" varchar(10) NOT NULL,
  "arrival_airport_code" varchar(10) NOT NULL,
  "scheduled_departure" timestamp without time zone NOT NULL,
  "scheduled_arrival" timestamp without time zone NOT NULL,
  "aircraft_type" varchar(255) NOT NULL,
  CONSTRAINT "flights_fk_airline" FOREIGN KEY ("airline_code") REFERENCES "airlines"("airline_code"),
  CONSTRAINT "flights_fk_departure_airport" FOREIGN KEY ("departure_airport_code") REFERENCES "airports"("airport_code"),
  CONSTRAINT "flights_fk_arrival_airport" FOREIGN KEY ("arrival_airport_code") REFERENCES "airports"("airport_code"),
  CONSTRAINT "flights_departure_arrival_check" CHECK ("departure_airport_code" <> "arrival_airport_code"),
  CONSTRAINT "flights_time_check" CHECK ("scheduled_arrival" > "scheduled_departure")
);

CREATE TABLE IF NOT EXISTS "bookings" (
  "booking_id" serial PRIMARY KEY,
  "booking_reference" varchar(12) NOT NULL UNIQUE,
  "created_date" date NOT NULL,
  "agent_id" integer NOT NULL,
  "passengers_id" integer NOT NULL,
  CONSTRAINT "bookings_created_date_check" CHECK ("created_date" <= CURRENT_DATE),
  CONSTRAINT "bookings_fk_agent" FOREIGN KEY ("agent_id") REFERENCES "agents"("agent_id"),
  CONSTRAINT "bookings_fk_passenger" FOREIGN KEY ("passengers_id") REFERENCES "passengers"("passengers_id")
);

CREATE TABLE IF NOT EXISTS "tickets" (
  "ticket_id" serial PRIMARY KEY,
  "ticket_number" varchar(20) NOT NULL UNIQUE,
  "booking_reference" varchar(12) NOT NULL,
  "issue_date" date NOT NULL,
  "total_fare" numeric(10,2) NOT NULL,
  "currency" char(3) NOT NULL,
  CONSTRAINT "tickets_total_fare_check" CHECK ("total_fare" >= 0),
  CONSTRAINT "tickets_fk_booking" FOREIGN KEY ("booking_reference") REFERENCES "bookings"("booking_reference")
);

CREATE TABLE IF NOT EXISTS "fare_rules" (
  "rule_id" serial PRIMARY KEY,
  "fare_basis_code" varchar(50) NOT NULL UNIQUE,
  "rule_type" varchar(255) NOT NULL,
  "rule_description" text NOT NULL
);

CREATE TABLE IF NOT EXISTS "itineraries" (
  "itinerary_id" serial PRIMARY KEY,
  "ticket_id" integer NOT NULL,
  "flight_id" integer NOT NULL,
  "segment_number" integer NOT NULL,
  "travel_class" varchar(255) NOT NULL,
  "seat_number" varchar(50) NOT NULL,
  "fare_basis_code" varchar(50) NOT NULL,
  CONSTRAINT "itineraries_ticket_segment_unique" UNIQUE ("ticket_id", "segment_number"),
  CONSTRAINT "itineraries_segment_number_check" CHECK ("segment_number" > 0),
  CONSTRAINT "itineraries_fk_ticket" FOREIGN KEY ("ticket_id") REFERENCES "tickets"("ticket_id"),
  CONSTRAINT "itineraries_fk_flight" FOREIGN KEY ("flight_id") REFERENCES "flights"("flight_id"),
  CONSTRAINT "itineraries_fk_fare" FOREIGN KEY ("fare_basis_code") REFERENCES "fare_rules"("fare_basis_code")
);

CREATE INDEX IF NOT EXISTS "idx_flights_airline_code" ON "flights" ("airline_code");
CREATE INDEX IF NOT EXISTS "idx_flights_departure_airport" ON "flights" ("departure_airport_code");
CREATE INDEX IF NOT EXISTS "idx_flights_arrival_airport" ON "flights" ("arrival_airport_code");
CREATE INDEX IF NOT EXISTS "idx_flights_scheduled_departure" ON "flights" ("scheduled_departure");

CREATE INDEX IF NOT EXISTS "idx_bookings_agent_id" ON "bookings" ("agent_id");
CREATE INDEX IF NOT EXISTS "idx_bookings_passengers_id" ON "bookings" ("passengers_id");

CREATE INDEX IF NOT EXISTS "idx_tickets_booking_reference" ON "tickets" ("booking_reference");

CREATE INDEX IF NOT EXISTS "idx_itineraries_ticket_id" ON "itineraries" ("ticket_id");
CREATE INDEX IF NOT EXISTS "idx_itineraries_flight_id" ON "itineraries" ("flight_id");
CREATE INDEX IF NOT EXISTS "idx_itineraries_fare_basis_code" ON "itineraries" ("fare_basis_code");
