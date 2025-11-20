INSERT INTO "airlines" ("airline_code", "airline_name", "alliance") VALUES
  ('SU', 'Aeroflot', 'SkyTeam'),
  ('AA', 'American Airlines', 'oneworld');

INSERT INTO "airports" ("airport_code", "airport_name", "city", "country") VALUES
  ('SVO', 'Sheremetyevo International Airport', 'Moscow', 'Russia'),
  ('JFK', 'John F. Kennedy International Airport', 'New York', 'USA'),
  ('LHR', 'Heathrow Airport', 'London', 'United Kingdom');

INSERT INTO "passengers" ("passengers_id", "first_name", "last_name", "date_of_birth", "document_number", "email", "phone") VALUES
  (1, 'Ilya', 'Chernov', '1995-04-12', '4011223344', 'ilya.chernov@example.com', '+74951234567');

INSERT INTO "agents" ("agent_id", "login", "first_name", "last_name", "position") VALUES
  (1, 'agent_svetlana', 'Svetlana', 'Ivanova', 'Senior Agent');

INSERT INTO "flights" ("flight_id", "flight_number", "airline_code", "departure_airport_code", "arrival_airport_code", "scheduled_departure", "scheduled_arrival", "aircraft_type") VALUES
  (1, 'SU1001', 'SU', 'SVO', 'JFK', '2025-06-01 09:00:00', '2025-06-01 13:00:00', 'Airbus A350'),
  (2, 'AA2002', 'AA', 'JFK', 'LHR', '2025-06-05 18:00:00', '2025-06-06 06:15:00', 'Boeing 777-300ER');

INSERT INTO "bookings" ("booking_id", "booking_reference", "created_date", "agent_id", "passengers_id") VALUES
  (1, 'AB1234', '2025-05-20', 1, 1);

INSERT INTO "tickets" ("ticket_id", "ticket_number", "booking_reference", "issue_date", "total_fare", "currency") VALUES
  (1, '5551234567890', 'AB1234', '2025-05-20', 1250.00, 'USD');

INSERT INTO "fare_rules" ("rule_id", "fare_basis_code", "rule_type", "rule_description") VALUES
  (1, 'Y26', 'Refundable', 'Full refund permitted before departure with no fee.'),
  (2, 'J90', 'Non-Refundable', 'Ticket is non-refundable after departure.');

INSERT INTO "itineraries" ("itinerary_id", "ticket_id", "flight_id", "segment_number", "travel_class", "seat_number", "fare_basis_code") VALUES
  (1, 1, 1, 1, 'Business', '2A', 'J90'),
  (2, 1, 2, 2, 'Business', '3A', 'J90');

