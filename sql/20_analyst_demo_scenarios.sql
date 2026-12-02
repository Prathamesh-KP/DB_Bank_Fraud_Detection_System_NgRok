-- Select the FinWatch database before creating analyst presentation scenarios.
USE finwatch_db;

-- Create nine realistic suspicious internal payments for the Analyst Dashboard demo.
-- Each payment uses the existing transfer_money and analyze_transaction procedures.
DROP PROCEDURE IF EXISTS load_analyst_demo_alerts;

DELIMITER $$
CREATE PROCEDURE load_analyst_demo_alerts()
BEGIN
    DECLARE v_rahul_current INT; DECLARE v_priya INT; DECLARE v_amit INT;
    DECLARE v_sneha INT; DECLARE v_vikram INT; DECLARE v_rohan INT;
    DECLARE v_rahul_customer INT; DECLARE v_priya_customer INT;
    DECLARE v_amit_customer INT; DECLARE v_sneha_customer INT;
    DECLARE v_rohan_customer INT; DECLARE v_vikram_customer INT;
    DECLARE v_rahul_device INT; DECLARE v_priya_device INT;
    DECLARE v_amit_device INT; DECLARE v_sneha_device INT;
    DECLARE v_rohan_device INT;

    -- Read the existing demonstration accounts used as senders and receivers.
    SELECT account_id, customer_id INTO v_rahul_current, v_rahul_customer
    FROM accounts WHERE account_number = 'FW100002';
    SELECT account_id, customer_id INTO v_priya, v_priya_customer
    FROM accounts WHERE account_number = 'FW100003';
    SELECT account_id, customer_id INTO v_amit, v_amit_customer
    FROM accounts WHERE account_number = 'FW100004';
    SELECT account_id, customer_id INTO v_sneha, v_sneha_customer
    FROM accounts WHERE account_number = 'FW100005';
    SELECT account_id, customer_id INTO v_vikram, v_vikram_customer
    FROM accounts WHERE account_number = 'FW100007';
    SELECT account_id, customer_id INTO v_rohan, v_rohan_customer
    FROM accounts WHERE account_number = 'FW100009';

    -- Create newly registered devices so the New Device rule can be demonstrated.
    INSERT INTO devices(customer_id, device_name, device_type, registration_date, status)
    VALUES (v_rahul_customer, CONCAT('Analyst Demo Rahul ', DATE_FORMAT(NOW(), '%H%i%s')), 'Mobile', NOW(), 'Active');
    SET v_rahul_device = LAST_INSERT_ID();
    INSERT INTO devices(customer_id, device_name, device_type, registration_date, status)
    VALUES (v_priya_customer, CONCAT('Analyst Demo Priya ', DATE_FORMAT(NOW(), '%H%i%s')), 'Mobile', NOW(), 'Active');
    SET v_priya_device = LAST_INSERT_ID();
    INSERT INTO devices(customer_id, device_name, device_type, registration_date, status)
    VALUES (v_amit_customer, CONCAT('Analyst Demo Amit ', DATE_FORMAT(NOW(), '%H%i%s')), 'Mobile', NOW(), 'Active');
    SET v_amit_device = LAST_INSERT_ID();
    INSERT INTO devices(customer_id, device_name, device_type, registration_date, status)
    VALUES (v_sneha_customer, CONCAT('Analyst Demo Sneha ', DATE_FORMAT(NOW(), '%H%i%s')), 'Mobile', NOW(), 'Active');
    SET v_sneha_device = LAST_INSERT_ID();
    INSERT INTO devices(customer_id, device_name, device_type, registration_date, status)
    VALUES (v_rohan_customer, CONCAT('Analyst Demo Rohan ', DATE_FORMAT(NOW(), '%H%i%s')), 'Mobile', NOW(), 'Active');
    SET v_rohan_device = LAST_INSERT_ID();

    -- Reset Rahul's saved payee time so the New Beneficiary rule fires in the first scenario.
    INSERT INTO beneficiaries(customer_id, beneficiary_name, nickname, beneficiary_account, ifsc, bank_name, added_date, status)
    VALUES (v_rahul_customer, 'Priya Deshmukh', 'Priya', 'FW100003', 'FINW0000001', 'DB Bank', NOW(), 'Active')
    ON DUPLICATE KEY UPDATE beneficiary_name = VALUES(beneficiary_name), added_date = NOW(), status = 'Active';

    -- Scenario 1: high-value night transfer to a new beneficiary from an unusual city.
    CALL transfer_money(v_rahul_current, v_priya, 'FW100003', 'Priya Deshmukh', 'FINW0000001', NULL,
        95000.00, 'IMPS', v_rahul_device, TIMESTAMP(CURDATE(), '02:10:00'), 'Pune',
        'ANALYST DEMO: high value, night, new beneficiary', @demo_id, @demo_ref, @demo_message);

    -- Scenario 2: Priya sends a high-value night transfer from a new device in another city.
    CALL transfer_money(v_priya, v_amit, 'FW100004', 'Amit Patel', 'FINW0000001', NULL,
        60000.00, 'IMPS', v_priya_device, TIMESTAMP(CURDATE(), '01:25:00'), 'Mumbai',
        'ANALYST DEMO: unusual location transfer', @demo_id, @demo_ref, @demo_message);

    -- Scenario 3: Amit performs a large transaction after midnight from Delhi.
    CALL transfer_money(v_amit, v_sneha, 'FW100005', 'Sneha Reddy', 'FINW0000001', NULL,
        55000.00, 'IMPS', v_amit_device, TIMESTAMP(CURDATE(), '03:05:00'), 'Delhi',
        'ANALYST DEMO: midnight high-value payment', @demo_id, @demo_ref, @demo_message);

    -- Scenario 4: Sneha sends a high-value payment from an unfamiliar Chennai location.
    CALL transfer_money(v_sneha, v_vikram, 'FW100007', 'Vikram Singh', 'FINW0000001', NULL,
        58000.00, 'IMPS', v_sneha_device, TIMESTAMP(CURDATE(), '02:40:00'), 'Chennai',
        'ANALYST DEMO: cross-city high-risk payment', @demo_id, @demo_ref, @demo_message);

    -- Scenarios 5-9: five rapid Rohan payments within ten minutes; the fifth triggers Rapid Transactions.
    CALL transfer_money(v_rohan, v_rahul_current, 'FW100002', 'Rahul Sharma', 'FINW0000001', NULL,
        2000.00, 'UPI', v_rohan_device, NOW(), 'Mumbai', 'ANALYST DEMO: rapid payment 1', @demo_id, @demo_ref, @demo_message);
    CALL transfer_money(v_rohan, v_priya, 'FW100003', 'Priya Deshmukh', 'FINW0000001', NULL,
        2000.00, 'UPI', v_rohan_device, NOW(), 'Mumbai', 'ANALYST DEMO: rapid payment 2', @demo_id, @demo_ref, @demo_message);
    CALL transfer_money(v_rohan, v_amit, 'FW100004', 'Amit Patel', 'FINW0000001', NULL,
        2000.00, 'UPI', v_rohan_device, NOW(), 'Mumbai', 'ANALYST DEMO: rapid payment 3', @demo_id, @demo_ref, @demo_message);
    CALL transfer_money(v_rohan, v_sneha, 'FW100005', 'Sneha Reddy', 'FINW0000001', NULL,
        2000.00, 'UPI', v_rohan_device, NOW(), 'Mumbai', 'ANALYST DEMO: rapid payment 4', @demo_id, @demo_ref, @demo_message);
    CALL transfer_money(v_rohan, v_vikram, 'FW100007', 'Vikram Singh', 'FINW0000001', NULL,
        2000.00, 'UPI', v_rohan_device, NOW(), 'Mumbai', 'ANALYST DEMO: rapid payment 5', @demo_id, @demo_ref, @demo_message);
END$$
DELIMITER ;

-- Run this line manually in MySQL Workbench to add nine demo alerts.
-- CALL load_analyst_demo_alerts();
