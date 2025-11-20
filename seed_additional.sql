
INSERT INTO "bookings" ("booking_id", "booking_reference", "created_date", "agent_id", "passengers_id") VALUES
  (2, 'AB5678', '2025-05-21', 1, 1),  
  (3, 'CD9012', '2025-05-21', 1, 1),  
  (4, 'EF3456', '2025-06-15', 1, 1),  
  (5, 'GH7890', '2025-06-20', 1, 1);  

-- Дополнительные билеты для новых бронирований
INSERT INTO "tickets" ("ticket_id", "ticket_number", "booking_reference", "issue_date", "total_fare", "currency") VALUES
  (2, '5551234567891', 'AB5678', '2025-05-21', 850.00, 'USD'),
  (3, '5551234567892', 'CD9012', '2025-05-21', 950.00, 'USD'),
  (4, '5551234567893', 'EF3456', '2025-06-15', 1100.00, 'USD'),
  (5, '5551234567894', 'GH7890', '2025-06-20', 1300.00, 'USD');

