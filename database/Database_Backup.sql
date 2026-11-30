-- Tiger Trucking database restore for a fresh local MySQL 8.4 instance.
-- Source: Team 02 repository commit 0b75690. Includes schema and sample data.
-- The example accounts use placeholder password hashes.
-- This file creates a new schema and contains no live AWS RDS records.

CREATE DATABASE Tiger_Trucking_Demo CHARACTER SET utf8mb4;

-- Team 02 - Good Driver Incentive Program
-- Database Schema
-- MySQL 8.0.16+ / AWS RDS
-- Fresh installs: schema.sql already includes migrations 001 and 002.
-- Existing installs: use numbered migrations instead of this file.

USE Tiger_Trucking_Demo;


-- =====================================================
-- USER ACCOUNT
-- =====================================================

CREATE TABLE USER_ACCOUNT (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    phone VARCHAR(20),
    account_status VARCHAR(20) NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
        ON UPDATE CURRENT_TIMESTAMP
);


-- =====================================================
-- ADMIN
-- =====================================================

CREATE TABLE ADMIN (
    admin_id INT PRIMARY KEY,

    CONSTRAINT fk_admin_user
        FOREIGN KEY (admin_id)
        REFERENCES USER_ACCOUNT(user_id)
);


-- =====================================================
-- SPONSOR ORGANIZATION
-- =====================================================

CREATE TABLE SPONSOR_ORGANIZATION (
    sponsor_id INT AUTO_INCREMENT PRIMARY KEY,
    sponsor_name VARCHAR(100) NOT NULL,
    status VARCHAR(20) NOT NULL,
    point_dollar_rate DECIMAL(10,2) NOT NULL,
    contact_email VARCHAR(100),
    phone VARCHAR(20),
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);


-- =====================================================
-- SPONSOR USER
-- =====================================================

CREATE TABLE SPONSOR_USER (
    sponsor_user_id INT PRIMARY KEY,
    sponsor_id INT NOT NULL,
    job_title VARCHAR(100),

    CONSTRAINT fk_sponsor_user_account
        FOREIGN KEY (sponsor_user_id)
        REFERENCES USER_ACCOUNT(user_id),

    CONSTRAINT fk_sponsor_user_sponsor
        FOREIGN KEY (sponsor_id)
        REFERENCES SPONSOR_ORGANIZATION(sponsor_id)
);


-- =====================================================
-- DRIVER
-- =====================================================

CREATE TABLE DRIVER (
    driver_id INT PRIMARY KEY,
    -- DEPRECATED: retained for the old backend until its RC#2 cutover.
    -- DRIVER_SPONSOR is authoritative for the RC#2 application.
    sponsor_id INT NULL,
    current_points BIGINT NOT NULL DEFAULT 0,
    participation_status VARCHAR(20) NOT NULL,
    joined_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_driver_user
        FOREIGN KEY (driver_id)
        REFERENCES USER_ACCOUNT(user_id),

    CONSTRAINT fk_driver_sponsor
        FOREIGN KEY (sponsor_id)
        REFERENCES SPONSOR_ORGANIZATION(sponsor_id)
);


-- Each membership owns its balance and program participation.
CREATE TABLE DRIVER_SPONSOR (
    driver_id INT NOT NULL,
    sponsor_id INT NOT NULL,
    current_points BIGINT NOT NULL DEFAULT 0,
    participation_status VARCHAR(20) NOT NULL,
    joined_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (driver_id, sponsor_id),
    INDEX idx_membership_sponsor_status (sponsor_id, participation_status),
    CONSTRAINT fk_membership_driver FOREIGN KEY (driver_id) REFERENCES DRIVER(driver_id),
    CONSTRAINT fk_membership_sponsor FOREIGN KEY (sponsor_id) REFERENCES SPONSOR_ORGANIZATION(sponsor_id),
    CONSTRAINT chk_membership_balance CHECK (current_points >= 0)
);


-- =====================================================
-- DRIVER APPLICATION
-- =====================================================

CREATE TABLE DRIVER_APPLICATION (
    application_id INT AUTO_INCREMENT PRIMARY KEY,
    driver_id INT NOT NULL,
    sponsor_id INT NOT NULL,
    decided_by_user_id INT NULL,
    submitted_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    status VARCHAR(20) NOT NULL,
    decision_at DATETIME NULL,
    reason VARCHAR(500),
    cdl_number VARCHAR(30) NULL,
    cdl_state CHAR(2) NULL,
    years_experience INT NULL,
    applicant_notes VARCHAR(500) NULL,
    pending_sponsor_id INT GENERATED ALWAYS AS
        (CASE WHEN status = 'PENDING' THEN sponsor_id ELSE NULL END) STORED,
    UNIQUE KEY uq_pending_application (driver_id, pending_sponsor_id),
    INDEX idx_application_driver_status (driver_id, status),

    CONSTRAINT fk_application_driver
        FOREIGN KEY (driver_id)
        REFERENCES DRIVER(driver_id),

    CONSTRAINT fk_application_sponsor
        FOREIGN KEY (sponsor_id)
        REFERENCES SPONSOR_ORGANIZATION(sponsor_id),

    CONSTRAINT fk_application_decided_by
        FOREIGN KEY (decided_by_user_id)
        REFERENCES USER_ACCOUNT(user_id)
);


-- =====================================================
-- POINT TRANSACTION
-- =====================================================

CREATE TABLE POINT_TRANSACTION (
    point_transaction_id INT AUTO_INCREMENT PRIMARY KEY,
    driver_id INT NOT NULL,
    sponsor_id INT NOT NULL,
    performed_by_user_id INT NULL,
    points_delta BIGINT NOT NULL,
    balance_after BIGINT NOT NULL,
    reason VARCHAR(500) NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_point_membership FOREIGN KEY (driver_id, sponsor_id)
        REFERENCES DRIVER_SPONSOR(driver_id, sponsor_id),

    CONSTRAINT fk_point_driver
        FOREIGN KEY (driver_id)
        REFERENCES DRIVER(driver_id),

    CONSTRAINT fk_point_sponsor
        FOREIGN KEY (sponsor_id)
        REFERENCES SPONSOR_ORGANIZATION(sponsor_id),

    CONSTRAINT fk_point_performed_by
        FOREIGN KEY (performed_by_user_id)
        REFERENCES USER_ACCOUNT(user_id)
);


-- =====================================================
-- RECURRING POINT SCHEDULE
-- =====================================================

CREATE TABLE RECURRING_POINT_SCHEDULE (
    schedule_id INT AUTO_INCREMENT PRIMARY KEY,
    driver_id INT NOT NULL,
    sponsor_id INT NOT NULL,
    created_by_user_id INT NOT NULL,
    points_amount BIGINT NOT NULL,
    reason VARCHAR(500),
    frequency VARCHAR(30) NOT NULL,
    next_run_at DATETIME,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    CONSTRAINT fk_schedule_membership FOREIGN KEY (driver_id, sponsor_id)
        REFERENCES DRIVER_SPONSOR(driver_id, sponsor_id),

    CONSTRAINT fk_schedule_driver
        FOREIGN KEY (driver_id)
        REFERENCES DRIVER(driver_id),

    CONSTRAINT fk_schedule_sponsor
        FOREIGN KEY (sponsor_id)
        REFERENCES SPONSOR_ORGANIZATION(sponsor_id),

    CONSTRAINT fk_schedule_created_by
        FOREIGN KEY (created_by_user_id)
        REFERENCES USER_ACCOUNT(user_id)
);


-- =====================================================
-- AUDIT EVENT
-- =====================================================

CREATE TABLE AUDIT_EVENT (
    audit_event_id INT AUTO_INCREMENT PRIMARY KEY,
    actor_user_id INT NULL,
    sponsor_id INT NULL,
    driver_id INT NULL,
    category VARCHAR(50) NOT NULL,
    subject_username VARCHAR(100),
    entity_type VARCHAR(50),
    entity_id INT,
    success BOOLEAN NOT NULL,
    reason_or_details VARCHAR(500),
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_audit_actor
        FOREIGN KEY (actor_user_id)
        REFERENCES USER_ACCOUNT(user_id),

    CONSTRAINT fk_audit_sponsor
        FOREIGN KEY (sponsor_id)
        REFERENCES SPONSOR_ORGANIZATION(sponsor_id),

    CONSTRAINT fk_audit_driver
        FOREIGN KEY (driver_id)
        REFERENCES DRIVER(driver_id)
);


-- =====================================================
-- PRODUCT
-- =====================================================

CREATE TABLE PRODUCT (
    product_id INT AUTO_INCREMENT PRIMARY KEY,
    api_source VARCHAR(50),
    external_product_id VARCHAR(200) UNIQUE,
    product_name VARCHAR(255) NOT NULL,
    description TEXT,
    dollar_price DECIMAL(12,2),
    availability VARCHAR(50),
    image_url VARCHAR(1000),
    category VARCHAR(100),
    last_refreshed_at DATETIME
);


-- =====================================================
-- CATALOG ITEM
-- =====================================================

CREATE TABLE CATALOG_ITEM (
    sponsor_id INT NOT NULL,
    product_id INT NOT NULL,
    point_price BIGINT NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    added_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (sponsor_id, product_id),

    CONSTRAINT fk_catalog_sponsor
        FOREIGN KEY (sponsor_id)
        REFERENCES SPONSOR_ORGANIZATION(sponsor_id),

    CONSTRAINT fk_catalog_product
        FOREIGN KEY (product_id)
        REFERENCES PRODUCT(product_id)
);


-- =====================================================
-- SHOPPING CART
-- =====================================================

CREATE TABLE SHOPPING_CART (
    cart_id INT AUTO_INCREMENT PRIMARY KEY,
    driver_id INT NOT NULL,
    sponsor_id INT NOT NULL,
    status VARCHAR(20) NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
        ON UPDATE CURRENT_TIMESTAMP,

    active_sponsor_id INT GENERATED ALWAYS AS
        (CASE WHEN status = 'ACTIVE' THEN sponsor_id ELSE NULL END) STORED,
    UNIQUE KEY uq_active_cart (driver_id, active_sponsor_id),
    UNIQUE KEY uq_cart_sponsor (cart_id, sponsor_id),
    CONSTRAINT fk_cart_membership FOREIGN KEY (driver_id, sponsor_id)
        REFERENCES DRIVER_SPONSOR(driver_id, sponsor_id),

    CONSTRAINT fk_cart_driver
        FOREIGN KEY (driver_id)
        REFERENCES DRIVER(driver_id),

    CONSTRAINT fk_cart_sponsor
        FOREIGN KEY (sponsor_id)
        REFERENCES SPONSOR_ORGANIZATION(sponsor_id)
);


-- =====================================================
-- CART ITEM
-- =====================================================

CREATE TABLE CART_ITEM (
    cart_id INT NOT NULL,
    sponsor_id INT NOT NULL,
    product_id INT NOT NULL,
    quantity INT NOT NULL,
    point_price_snapshot BIGINT NOT NULL,

    PRIMARY KEY (cart_id, sponsor_id, product_id),

    CONSTRAINT fk_cart_item_cart_sponsor
        FOREIGN KEY (cart_id, sponsor_id)
        REFERENCES SHOPPING_CART(cart_id, sponsor_id),

    CONSTRAINT fk_cart_item_catalog
        FOREIGN KEY (sponsor_id, product_id)
        REFERENCES CATALOG_ITEM(sponsor_id, product_id)
);


-- =====================================================
-- CUSTOMER ORDER
-- =====================================================

CREATE TABLE CUSTOMER_ORDER (
    order_id INT AUTO_INCREMENT PRIMARY KEY,
    driver_id INT NOT NULL,
    sponsor_id INT NOT NULL,
    placed_by_user_id INT NOT NULL,
    status VARCHAR(30) NOT NULL,
    total_points BIGINT NOT NULL,
    total_dollar_amount DECIMAL(12,2),
    placed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    cancelled_at DATETIME NULL,

    UNIQUE KEY uq_order_sponsor (order_id, sponsor_id),
    CONSTRAINT fk_order_membership FOREIGN KEY (driver_id, sponsor_id)
        REFERENCES DRIVER_SPONSOR(driver_id, sponsor_id),

    CONSTRAINT fk_order_driver
        FOREIGN KEY (driver_id)
        REFERENCES DRIVER(driver_id),

    CONSTRAINT fk_order_sponsor
        FOREIGN KEY (sponsor_id)
        REFERENCES SPONSOR_ORGANIZATION(sponsor_id),

    CONSTRAINT fk_order_placed_by
        FOREIGN KEY (placed_by_user_id)
        REFERENCES USER_ACCOUNT(user_id)
);


-- =====================================================
-- ORDER ITEM
-- =====================================================

CREATE TABLE ORDER_ITEM (
    order_id INT NOT NULL,
    line_number INT NOT NULL,
    sponsor_id INT NOT NULL,
    product_id INT NOT NULL,
    quantity INT NOT NULL,
    unit_point_price BIGINT NOT NULL,
    unit_dollar_price DECIMAL(12,2),

    PRIMARY KEY (order_id, line_number),

    CONSTRAINT fk_order_item_order_sponsor
        FOREIGN KEY (order_id, sponsor_id)
        REFERENCES CUSTOMER_ORDER(order_id, sponsor_id),

    CONSTRAINT fk_order_item_catalog
        FOREIGN KEY (sponsor_id, product_id)
        REFERENCES CATALOG_ITEM(sponsor_id, product_id)
);


-- =====================================================
-- NOTIFICATION
-- =====================================================

CREATE TABLE NOTIFICATION (
    notification_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    notification_type VARCHAR(40) NOT NULL,
    message TEXT NOT NULL,
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_notification_user
        FOREIGN KEY (user_id)
        REFERENCES USER_ACCOUNT(user_id)
);


-- =====================================================
-- ALERT PREFERENCE
-- =====================================================

CREATE TABLE ALERT_PREFERENCE (
    user_id INT PRIMARY KEY,
    point_change_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    order_summary_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    drop_alert_enabled BOOLEAN NOT NULL DEFAULT TRUE,

    CONSTRAINT fk_alert_preference_user
        FOREIGN KEY (user_id)
        REFERENCES USER_ACCOUNT(user_id)
);


-- =====================================================
-- ABOUT RELEASE
-- =====================================================

CREATE TABLE ABOUT_RELEASE (
    release_id INT AUTO_INCREMENT PRIMARY KEY,
    team_number INT NOT NULL,
    version_number VARCHAR(30) NOT NULL,
    release_date DATE NOT NULL,
    product_name VARCHAR(100) NOT NULL,
    product_description TEXT
);


-- Optional security-question recovery (existing deployments: see migration 003).
CREATE TABLE USER_SECURITY_QUESTION (
    security_question_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    question_number TINYINT NOT NULL,
    question_text VARCHAR(255) NOT NULL,
    answer_hash VARCHAR(255) NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY unique_user_question (user_id, question_number),
    CONSTRAINT fk_security_question_user FOREIGN KEY (user_id)
        REFERENCES USER_ACCOUNT(user_id) ON DELETE CASCADE
);


START TRANSACTION;

-- Team 02 - Good Driver Incentive Program
-- Test / Seed Data

USE Tiger_Trucking_Demo;


-- =====================================================
-- TEST USERS
-- =====================================================

INSERT INTO USER_ACCOUNT
(user_id, username, password_hash, first_name, last_name, email,
 phone, account_status)
VALUES
(900001, 'testadmin', 'TEST_HASH_ONLY', 'Test', 'Admin',
 'testadmin@example.com', '555-0001', 'ACTIVE'),

(900002, 'testsponsor', 'TEST_HASH_ONLY', 'Test', 'Sponsor',
 'testsponsor@example.com', '555-0002', 'ACTIVE'),

(900003, 'testdriver', 'TEST_HASH_ONLY', 'Test', 'Driver',
 'testdriver@example.com', '555-0003', 'ACTIVE');


-- Admin
INSERT INTO ADMIN (admin_id)
VALUES (900001);


-- Sponsor organization
INSERT INTO SPONSOR_ORGANIZATION
(sponsor_id, sponsor_name, status, point_dollar_rate,
 contact_email, phone)
VALUES
(900001, 'Tiger Test Trucking', 'ACTIVE', 0.01,
 'sponsor@example.com', '555-1000');


-- Sponsor user
INSERT INTO SPONSOR_USER
(sponsor_user_id, sponsor_id, job_title)
VALUES
(900002, 900001, 'Safety Manager');


-- Driver
INSERT INTO DRIVER
(driver_id, sponsor_id, current_points, participation_status)
VALUES
(900003, NULL, 0, 'APPLICANT');


-- =====================================================
-- DRIVER APPLICATION / APPROVAL
-- =====================================================

INSERT INTO DRIVER_APPLICATION
(application_id, driver_id, sponsor_id,
 decided_by_user_id, status, reason)
VALUES
(900001, 900003, 900001,
 NULL, 'PENDING', 'Test sponsor application');

UPDATE DRIVER_APPLICATION
SET status = 'APPROVED',
    decided_by_user_id = 900002,
    decision_at = CURRENT_TIMESTAMP,
    reason = 'Test application approved'
WHERE application_id = 900001;

UPDATE DRIVER
SET sponsor_id = 900001,
    participation_status = 'ACTIVE'
WHERE driver_id = 900003;


INSERT INTO DRIVER_SPONSOR
(driver_id, sponsor_id, current_points, participation_status, joined_at)
SELECT driver_id, sponsor_id, current_points, participation_status, joined_at
FROM DRIVER WHERE sponsor_id IS NOT NULL;

-- =====================================================
-- POINTS
-- =====================================================

UPDATE DRIVER_SPONSOR
SET current_points = 1000
WHERE driver_id = 900003 AND sponsor_id = 900001;

INSERT INTO POINT_TRANSACTION
(point_transaction_id, driver_id, sponsor_id,
 performed_by_user_id, points_delta, balance_after, reason)
VALUES
(900001, 900003, 900001,
 900002, 1000, 1000, 'Test safe-driving award');


-- Recurring points
INSERT INTO RECURRING_POINT_SCHEDULE
(schedule_id, driver_id, sponsor_id,
 created_by_user_id, points_amount,
 reason, frequency, next_run_at, is_active)
VALUES
(900001, 900003, 900001,
 900002, 100,
 'Monthly safe-driving award',
 'MONTHLY',
 DATE_ADD(CURRENT_TIMESTAMP, INTERVAL 1 MONTH),
 TRUE);


-- =====================================================
-- PRODUCT / CATALOG
-- =====================================================

INSERT INTO PRODUCT
(product_id, api_source, external_product_id,
 product_name, description, dollar_price,
 availability, image_url, category, last_refreshed_at)
VALUES
(900001, 'TEST_API', 'TEST-PRODUCT-001',
 'Test Gift Card',
 'Test product for Team02 database',
 5.00, 'AVAILABLE', NULL, 'Rewards',
 CURRENT_TIMESTAMP);

INSERT INTO CATALOG_ITEM
(sponsor_id, product_id, point_price, is_active)
VALUES
(900001, 900001, 500, TRUE);


-- =====================================================
-- SHOPPING CART
-- =====================================================

INSERT INTO SHOPPING_CART
(cart_id, driver_id, sponsor_id, status)
VALUES
(900001, 900003, 900001, 'ACTIVE');

INSERT INTO CART_ITEM
(cart_id, sponsor_id, product_id,
 quantity, point_price_snapshot)
VALUES
(900001, 900001, 900001, 1, 500);


-- =====================================================
-- ORDER
-- =====================================================

INSERT INTO CUSTOMER_ORDER
(order_id, driver_id, sponsor_id,
 placed_by_user_id, status,
 total_points, total_dollar_amount)
VALUES
(900001, 900003, 900001,
 900003, 'PLACED', 500, 5.00);

INSERT INTO ORDER_ITEM
(order_id, line_number, sponsor_id,
 product_id, quantity,
 unit_point_price, unit_dollar_price)
VALUES
(900001, 1, 900001,
 900001, 1, 500, 5.00);

UPDATE SHOPPING_CART
SET status = 'CHECKED_OUT'
WHERE cart_id = 900001;

UPDATE DRIVER_SPONSOR
SET current_points = 500
WHERE driver_id = 900003 AND sponsor_id = 900001;

INSERT INTO POINT_TRANSACTION
(point_transaction_id, driver_id, sponsor_id,
 performed_by_user_id, points_delta,
 balance_after, reason)
VALUES
(900002, 900003, 900001,
 900003, -500, 500,
 'Test catalog purchase');


-- =====================================================
-- ALERTS / NOTIFICATION
-- =====================================================

INSERT INTO ALERT_PREFERENCE
(user_id, point_change_enabled,
 order_summary_enabled, drop_alert_enabled)
VALUES
(900003, TRUE, TRUE, TRUE);

INSERT INTO NOTIFICATION
(notification_id, user_id,
 notification_type, message, is_read)
VALUES
(900001, 900003,
 'ORDER',
 'Your test order was placed successfully.',
 FALSE);


-- =====================================================
-- AUDIT EVENT
-- =====================================================

INSERT INTO AUDIT_EVENT
(audit_event_id, actor_user_id,
 sponsor_id, driver_id,
 category, subject_username,
 entity_type, entity_id,
 success, reason_or_details)
VALUES
(900001, 900002,
 900001, 900003,
 'APPLICATION',
 'testdriver',
 'DRIVER_APPLICATION',
 900001,
 TRUE,
 'Test application approved');


-- =====================================================
-- ABOUT RELEASE
-- =====================================================

INSERT INTO ABOUT_RELEASE
(release_id, team_number, version_number,
 release_date, product_name, product_description)
VALUES
(900001, 2, '1.0',
 CURRENT_DATE,
 'Good Driver Incentive Program',
 'Team 02 test release');

-- RC#2: the same driver participates in another independent program.
INSERT INTO SPONSOR_ORGANIZATION
(sponsor_id, sponsor_name, status, point_dollar_rate)
VALUES (900010, 'Second RC2 Test Sponsor', 'ACTIVE', 0.02);
INSERT INTO DRIVER_SPONSOR
(driver_id, sponsor_id, current_points, participation_status)
VALUES (900003, 900010, 200, 'ACTIVE');
INSERT INTO POINT_TRANSACTION
(driver_id, sponsor_id, performed_by_user_id, points_delta, balance_after, reason)
VALUES (900003, 900010, 900001, 200, 200, 'Second sponsor welcome award');
INSERT INTO CATALOG_ITEM (sponsor_id, product_id, point_price, is_active)
VALUES (900010, 900001, 250, TRUE);
INSERT INTO SHOPPING_CART (driver_id, sponsor_id, status)
VALUES (900003, 900010, 'ACTIVE');
-- Temporary legacy snapshot for backend tests during the application transition.
UPDATE DRIVER SET current_points = 500 WHERE driver_id = 900003;


-- Team 02 - Good Driver Incentive Program
-- DEMO DATA for the final demo (Demo Guidance-F26): 2 sponsor organizations, 2 sponsor users and 2+ drivers
-- per organization, 2 admins, open driver applications to accept and reject, plus point history, catalog items,
-- orders, and schedules so reports have something to show.
--
-- The last section also fills in Tiger Test Trucking (sponsor 900001), the company of the testsponsor / testdriver
-- logins given to the instructor in Demo Info, so it needs the seed_test_data.sql rows 900001-900003 (already on
-- RDS). It adds to their balances instead of overwriting them.
--
-- Run ONCE after schema.sql and seed_test_data.sql. IDs are in the 910000 range so they
-- don't collide with the test seed. Every account gets the placeholder hash 'TEST_HASH_ONLY', which can't be
-- logged into; then, from backend/, run:
--     python scripts/set_test_passwords.py "<demo password>"
-- to give every placeholder account a real password. Don't commit the password (this repo is public).
--
-- Workbench: auto-commit is OFF there, so run COMMIT; afterwards.

-- =====================================================
-- ACCOUNTS
-- =====================================================

INSERT INTO USER_ACCOUNT (user_id, username, password_hash, first_name, last_name, email, phone, account_status) VALUES
-- admins
(910001, 'demoadmin1',   'TEST_HASH_ONLY', 'Avery',  'Collins',  'demoadmin1@example.com',   '864-555-0101', 'ACTIVE'),
(910002, 'demoadmin2',   'TEST_HASH_ONLY', 'Jordan', 'Mitchell', 'demoadmin2@example.com',   '864-555-0102', 'ACTIVE'),
-- Palmetto Freight Lines sponsor users
(910011, 'pfl_sponsor1', 'TEST_HASH_ONLY', 'Rachel', 'Greene',   'rgreene@example.com',      '864-555-0111', 'ACTIVE'),
(910012, 'pfl_sponsor2', 'TEST_HASH_ONLY', 'Owen',   'Patel',    'opatel@example.com',       '864-555-0112', 'ACTIVE'),
-- Blue Ridge Haulers sponsor users
(910013, 'brh_sponsor1', 'TEST_HASH_ONLY', 'Lena',   'Ward',     'lward@example.com',        '828-555-0113', 'ACTIVE'),
(910014, 'brh_sponsor2', 'TEST_HASH_ONLY', 'Victor', 'Nguyen',   'vnguyen@example.com',      '828-555-0114', 'ACTIVE'),
-- drivers already in programs
(910021, 'demodriver1',  'TEST_HASH_ONLY', 'Marcus', 'Hill',     'mhill@example.com',        '864-555-0121', 'ACTIVE'),
(910022, 'demodriver2',  'TEST_HASH_ONLY', 'Ana',    'Lopez',    'alopez@example.com',       '864-555-0122', 'ACTIVE'),
(910023, 'demodriver3',  'TEST_HASH_ONLY', 'Jake',   'Turner',   'jturner@example.com',      '828-555-0123', 'ACTIVE'),
(910024, 'demodriver4',  'TEST_HASH_ONLY', 'Priya',  'Shah',     'pshah@example.com',        '828-555-0124', 'ACTIVE'),
-- applicants with open applications
(910031, 'applicant1',   'TEST_HASH_ONLY', 'Dana',   'Brooks',   'dbrooks@example.com',      '864-555-0131', 'ACTIVE'),
(910032, 'applicant2',   'TEST_HASH_ONLY', 'Tyler',  'Reed',     'treed@example.com',        '864-555-0132', 'ACTIVE'),
(910033, 'applicant3',   'TEST_HASH_ONLY', 'Sam',    'Ortiz',    'sortiz@example.com',       '828-555-0133', 'ACTIVE');

INSERT INTO ADMIN (admin_id) VALUES (910001), (910002);

INSERT INTO SPONSOR_ORGANIZATION (sponsor_id, sponsor_name, status, point_dollar_rate, contact_email, phone) VALUES
(910001, 'Palmetto Freight Lines', 'ACTIVE', 0.01, 'rewards@palmettofreight.example.com', '864-555-1000'),
(910002, 'Blue Ridge Haulers',     'ACTIVE', 0.02, 'drivers@blueridgehaulers.example.com', '828-555-2000');

INSERT INTO SPONSOR_USER (sponsor_user_id, sponsor_id, job_title) VALUES
(910011, 910001, 'Safety Manager'),
(910012, 910001, 'Fleet Coordinator'),
(910013, 910002, 'Driver Programs Lead'),
(910014, 910002, 'Operations Manager');

-- DRIVER keeps the legacy single-sponsor columns; DRIVER_SPONSOR is authoritative.
INSERT INTO DRIVER (driver_id, sponsor_id, current_points, participation_status) VALUES
(910021, 910001, 3500, 'ACTIVE'),
(910022, 910001, 2500, 'ACTIVE'),
(910023, 910002, 1550, 'ACTIVE'),
(910024, 910002, 1300, 'ACTIVE'),
(910031, NULL, 0, 'APPLICANT'),
(910032, NULL, 0, 'APPLICANT'),
(910033, NULL, 0, 'APPLICANT');

-- Ana Lopez (910022) drives for both sponsors (RC#2 multiple sponsors).
INSERT INTO DRIVER_SPONSOR (driver_id, sponsor_id, current_points, participation_status, joined_at) VALUES
(910021, 910001, 3500, 'ACTIVE', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 60 DAY)),
(910022, 910001, 2500, 'ACTIVE', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 45 DAY)),
(910022, 910002,  600, 'ACTIVE', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 10 DAY)),
(910023, 910002, 1550, 'ACTIVE', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 50 DAY)),
(910024, 910002, 1300, 'ACTIVE', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 30 DAY));

INSERT INTO ALERT_PREFERENCE (user_id, point_change_enabled, order_summary_enabled, drop_alert_enabled) VALUES
(910021, TRUE, TRUE, TRUE), (910022, TRUE, TRUE, TRUE), (910023, TRUE, TRUE, TRUE), (910024, TRUE, FALSE, TRUE),
(910031, TRUE, TRUE, TRUE), (910032, TRUE, TRUE, TRUE), (910033, TRUE, TRUE, TRUE);

-- =====================================================
-- APPLICATIONS (3 open: accept Dana, reject Tyler, Sam is for Blue Ridge)
-- =====================================================

INSERT INTO DRIVER_APPLICATION
(application_id, driver_id, sponsor_id, decided_by_user_id, submitted_at, status, decision_at, reason,
 cdl_number, cdl_state, years_experience, applicant_notes) VALUES
(910001, 910021, 910001, 910011, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 61 DAY), 'APPROVED', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 60 DAY),
 'Clean record', 'SC1234567', 'SC', 8, 'Regional routes out of Greenville.'),
(910002, 910022, 910001, 910012, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 46 DAY), 'APPROVED', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 45 DAY),
 'Welcome aboard', 'SC7654321', 'SC', 5, NULL),
(910003, 910022, 910002, 910013, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 11 DAY), 'APPROVED', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 10 DAY),
 'Approved for weekend loads', 'SC7654321', 'SC', 5, 'Weekend runs only.'),
(910004, 910023, 910002, 910013, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 51 DAY), 'APPROVED', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 50 DAY),
 'Experienced long-haul driver', 'NC2223334', 'NC', 12, NULL),
(910005, 910024, 910002, 910014, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 31 DAY), 'APPROVED', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 30 DAY),
 'Approved', 'NC5556667', 'NC', 3, NULL),
(910006, 910031, 910001, NULL, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 2 DAY), 'PENDING', NULL, NULL,
 'SC9081726', 'SC', 6, 'Six years flatbed, no violations. Looking for a safety-focused program.'),
(910007, 910032, 910001, NULL, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 1 DAY), 'PENDING', NULL, NULL,
 'GA1029384', 'GA', 1, 'New CDL holder.'),
(910008, 910033, 910002, NULL, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 3 DAY), 'PENDING', NULL, NULL,
 'NC4455667', 'NC', 4, 'Interested in Blue Ridge regional routes.');

-- =====================================================
-- POINTS (balance_after matches DRIVER_SPONSOR.current_points above)
-- Purchases / refunds say "purchase" / "Refund" so reports can tell them from sponsor awards.
-- =====================================================

INSERT INTO POINT_TRANSACTION (driver_id, sponsor_id, performed_by_user_id, points_delta, balance_after, reason, created_at) VALUES
(910021, 910001, 910011,  5000, 5000, 'Welcome bonus',                         DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 60 DAY)),
(910021, 910001, 910011,  1500, 6500, '30 days of on-time deliveries',         DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 30 DAY)),
(910021, 910001, 910012,  -500, 6000, 'Late log submission',                   DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 20 DAY)),
(910021, 910001, 910021, -2500, 3500, 'Catalog purchase, order #910001',       DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 14 DAY)),
(910022, 910001, 910012,  3000, 3000, 'Welcome bonus',                         DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 45 DAY)),
(910022, 910001, 910011,  1000, 4000, 'Clean roadside inspection',             DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 25 DAY)),
(910022, 910001, 910022, -2000, 2000, 'Catalog purchase, order #910003',       DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 9 DAY)),
(910022, 910001, 910011,  2000, 4000, 'Refund for cancelled order #910003',    DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 8 DAY)),
(910022, 910001, 910022, -1500, 2500, 'Catalog purchase, order #910002',       DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 3 DAY)),
(910022, 910002, 910013,   600,  600, 'Welcome bonus',                         DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 10 DAY)),
(910023, 910002, 910013,  2000, 2000, 'Welcome bonus',                         DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 50 DAY)),
(910023, 910002, 910014,   800, 2800, 'Zero hard-braking events this month',   DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 22 DAY)),
(910023, 910002, 910023, -1250, 1550, 'Catalog purchase, order #910004',       DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 6 DAY)),
(910024, 910002, 910014,  1500, 1500, 'Welcome bonus',                         DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 30 DAY)),
(910024, 910002, 910013,  -200, 1300, 'Speeding alert on I-40',                DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 12 DAY));

INSERT INTO RECURRING_POINT_SCHEDULE
(driver_id, sponsor_id, created_by_user_id, points_amount, reason, frequency, next_run_at, is_active) VALUES
(910021, 910001, 910011, 250, 'Weekly safe-driving bonus',  'WEEKLY',  DATE_ADD(CURRENT_TIMESTAMP, INTERVAL 3 DAY), TRUE),
(910023, 910002, 910013, 500, 'Monthly clean-record bonus', 'MONTHLY', DATE_ADD(CURRENT_TIMESTAMP, INTERVAL 12 DAY), TRUE);

-- =====================================================
-- CATALOG (non-eBay demo products; sponsors can add real eBay items from the Catalog page)
-- point price = dollar price / point_dollar_rate
-- =====================================================

INSERT INTO PRODUCT (product_id, api_source, external_product_id, product_name, description, dollar_price,
                     availability, image_url, category, last_refreshed_at) VALUES
(910001, 'DEMO', 'DEMO-HEADSET',  'Wireless Bluetooth Trucker Headset', 'Noise-canceling headset with a boom mic for hands-free calls.', 25.00, 'AVAILABLE', NULL, 'Electronics', CURRENT_TIMESTAMP),
(910002, 'DEMO', 'DEMO-MUG',      'Insulated Travel Mug, 20 oz',        'Keeps coffee hot for 12 hours. Fits most cab cup holders.',      15.00, 'AVAILABLE', NULL, 'Kitchen',     CURRENT_TIMESTAMP),
(910003, 'DEMO', 'DEMO-GIFTCARD', 'Truck Stop Gift Card, $20',          'Good for fuel, food, and showers at participating stops.',       20.00, 'AVAILABLE', NULL, 'Gift cards',  CURRENT_TIMESTAMP),
(910004, 'DEMO', 'DEMO-CUSHION',  '12V Heated Seat Cushion',            'Plugs into the cab outlet. Three heat settings.',                35.00, 'AVAILABLE', NULL, 'Comfort',     CURRENT_TIMESTAMP);

INSERT INTO CATALOG_ITEM (sponsor_id, product_id, point_price, is_active) VALUES
(910001, 910001, 2500, TRUE), (910001, 910002, 1500, TRUE), (910001, 910003, 2000, TRUE), (910001, 910004, 3500, TRUE),
(910002, 910001, 1250, TRUE), (910002, 910003, 1000, TRUE), (910002, 910004, 1750, TRUE);

-- =====================================================
-- ORDERS (one each: delivered, placed, cancelled + refunded, shipped)
-- =====================================================

INSERT INTO CUSTOMER_ORDER (order_id, driver_id, sponsor_id, placed_by_user_id, status, total_points,
                            total_dollar_amount, placed_at, cancelled_at) VALUES
(910001, 910021, 910001, 910021, 'DELIVERED', 2500, 25.00, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 14 DAY), NULL),
(910002, 910022, 910001, 910022, 'PLACED',    1500, 15.00, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 3 DAY),  NULL),
(910003, 910022, 910001, 910022, 'CANCELLED', 2000, 20.00, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 9 DAY),  DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 8 DAY)),
(910004, 910023, 910002, 910023, 'SHIPPED',   1250, 25.00, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 6 DAY),  NULL);

INSERT INTO ORDER_ITEM (order_id, line_number, sponsor_id, product_id, quantity, unit_point_price, unit_dollar_price) VALUES
(910001, 1, 910001, 910001, 1, 2500, 25.00),
(910002, 1, 910001, 910002, 1, 1500, 15.00),
(910003, 1, 910001, 910003, 1, 2000, 20.00),
(910004, 1, 910002, 910001, 1, 1250, 25.00);

-- =====================================================
-- NOTIFICATIONS
-- =====================================================

INSERT INTO NOTIFICATION (user_id, notification_type, message, is_read, created_at) VALUES
(910021, 'POINT_CHANGE', '1,500 points were added by Palmetto Freight Lines: 30 days of on-time deliveries. New balance: 6,500.', TRUE,  DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 30 DAY)),
(910021, 'POINT_CHANGE', '500 points were deducted by Palmetto Freight Lines: Late log submission. New balance: 6,000.',         FALSE, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 20 DAY)),
(910021, 'ORDER',        'Order #910001 was placed: Wireless Bluetooth Trucker Headset for 2,500 points.',                     FALSE, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 14 DAY)),
(910022, 'ORDER',        'Order #910003 was cancelled and 2,000 points were refunded.',                                          FALSE, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 8 DAY)),
(910023, 'ORDER',        'Order #910004 has shipped.',                                                                           FALSE, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 4 DAY)),
(910024, 'POINT_CHANGE', '200 points were deducted by Blue Ridge Haulers: Speeding alert on I-40. New balance: 1,300.',         FALSE, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 12 DAY));

-- =====================================================
-- AUDIT HISTORY (the app adds more as it's used)
-- =====================================================

INSERT INTO AUDIT_EVENT (actor_user_id, sponsor_id, driver_id, category, subject_username, entity_type, entity_id,
                         success, reason_or_details, created_at) VALUES
(910001, 910001, NULL, 'ACCOUNT', 'Palmetto Freight Lines', 'SPONSOR_ORGANIZATION', 910001, TRUE, 'Created sponsor Palmetto Freight Lines (1 point = $0.01)', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 70 DAY)),
(910001, 910002, NULL, 'ACCOUNT', 'Blue Ridge Haulers',     'SPONSOR_ORGANIZATION', 910002, TRUE, 'Created sponsor Blue Ridge Haulers (1 point = $0.02)',     DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 70 DAY)),
(910011, 910001, 910021, 'APPLICATION', 'demodriver1', 'DRIVER_APPLICATION', 910001, TRUE, 'Application approved: Clean record', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 60 DAY)),
(910011, 910001, 910021, 'POINT_CHANGE', 'demodriver1', 'POINT_TRANSACTION', NULL, TRUE, '30 days of on-time deliveries (+1500)', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 30 DAY)),
(910012, 910001, 910021, 'POINT_CHANGE', 'demodriver1', 'POINT_TRANSACTION', NULL, TRUE, 'Late log submission (-500)',            DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 20 DAY)),
(NULL, NULL, NULL, 'LOGIN', 'demodriver2', 'USER_ACCOUNT', 910022, FALSE, 'Failed login: wrong password', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 5 DAY)),
(910022, NULL, 910022, 'LOGIN', 'demodriver2', 'USER_ACCOUNT', 910022, TRUE, 'Signed in', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 5 DAY)),
(910011, 910001, 910022, 'ORDER', 'demodriver2', 'CUSTOMER_ORDER', 910003, TRUE, 'Cancelled order #910003 and refunded 2,000 points', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 8 DAY));

-- =====================================================
-- TIGER TEST TRUCKING (sponsor 900001): the instructor's Demo Info logins
-- testadmin / testsponsor / testdriver come from seed_test_data.sql. This gives their company a second sponsor
-- user, a second driver, two open applications to accept/reject, a real catalog, and more history for testdriver.
-- testdriver's balance is ADDED to (never overwritten), so it is safe on RDS where the app already changed it.
-- =====================================================

INSERT INTO USER_ACCOUNT (user_id, username, password_hash, first_name, last_name, email, phone, account_status) VALUES
(910015, 'tiger_sponsor2', 'TEST_HASH_ONLY', 'Megan',  'Foster',  'mfoster@example.com',  '864-555-0115', 'ACTIVE'),
(910025, 'tigerdriver2',   'TEST_HASH_ONLY', 'Lucas',  'Bennett', 'lbennett@example.com', '864-555-0125', 'ACTIVE'),
(910034, 'applicant4',     'TEST_HASH_ONLY', 'Kayla',  'Morris',  'kmorris@example.com',  '864-555-0134', 'ACTIVE'),
(910035, 'applicant5',     'TEST_HASH_ONLY', 'Devin',  'Price',   'dprice@example.com',   '864-555-0135', 'ACTIVE');

INSERT INTO SPONSOR_USER (sponsor_user_id, sponsor_id, job_title) VALUES (910015, 900001, 'Driver Rewards Coordinator');

INSERT INTO DRIVER (driver_id, sponsor_id, current_points, participation_status) VALUES
(910025, 900001, 0, 'ACTIVE'),
(910034, NULL, 0, 'APPLICANT'),
(910035, NULL, 0, 'APPLICANT');

INSERT INTO DRIVER_SPONSOR (driver_id, sponsor_id, current_points, participation_status, joined_at) VALUES
(910025, 900001, 0, 'ACTIVE', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 40 DAY));

INSERT INTO ALERT_PREFERENCE (user_id, point_change_enabled, order_summary_enabled, drop_alert_enabled) VALUES
(910025, TRUE, TRUE, TRUE), (910034, TRUE, TRUE, TRUE), (910035, TRUE, TRUE, TRUE);

INSERT INTO DRIVER_APPLICATION
(application_id, driver_id, sponsor_id, decided_by_user_id, submitted_at, status, decision_at, reason,
 cdl_number, cdl_state, years_experience, applicant_notes) VALUES
(910009, 910025, 900001, 900002, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 41 DAY), 'APPROVED', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 40 DAY),
 'Strong safety record', 'SC3141592', 'SC', 7, NULL),
(910010, 910034, 900001, NULL, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 2 DAY), 'PENDING', NULL, NULL,
 'SC2718281', 'SC', 9, 'Nine years of regional reefer loads, no accidents.'),
(910011, 910035, 900001, NULL, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 1 DAY), 'PENDING', NULL, NULL,
 'GA1618033', 'GA', 0, 'Just finished CDL school.');

-- Tiger's catalog: the four demo products, priced from Tiger's own point value (whatever it is on RDS).
INSERT IGNORE INTO CATALOG_ITEM (sponsor_id, product_id, point_price, is_active)
SELECT 900001, p.product_id, CEIL(p.dollar_price / s.point_dollar_rate), TRUE
  FROM PRODUCT p JOIN SPONSOR_ORGANIZATION s ON s.sponsor_id = 900001
 WHERE p.product_id IN (910001, 910002, 910003, 910004);

SET @mug_points := (SELECT point_price FROM CATALOG_ITEM WHERE sponsor_id = 900001 AND product_id = 910002);
SET @card_points := (SELECT point_price FROM CATALOG_ITEM WHERE sponsor_id = 900001 AND product_id = 910003);

-- Lucas Bennett (910025): awards, a deduction, a delivered order. Ends at 3,850 minus the gift card price (1,850 at $0.01).
INSERT INTO POINT_TRANSACTION (driver_id, sponsor_id, performed_by_user_id, points_delta, balance_after, reason, created_at) VALUES
(910025, 900001, 900002,  3000, 3000, 'Welcome bonus',                      DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 40 DAY)),
(910025, 900001, 910015,  1000, 4000, 'Perfect pre-trip inspections',       DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 21 DAY)),
(910025, 900001, 900002,  -150, 3850, 'Missed check-in call',               DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 15 DAY));
INSERT INTO CUSTOMER_ORDER (order_id, driver_id, sponsor_id, placed_by_user_id, status, total_points, total_dollar_amount, placed_at)
VALUES (910005, 910025, 900001, 910025, 'DELIVERED', @card_points, 20.00, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 10 DAY));
INSERT INTO ORDER_ITEM (order_id, line_number, sponsor_id, product_id, quantity, unit_point_price, unit_dollar_price)
VALUES (910005, 1, 900001, 910003, 1, @card_points, 20.00);
INSERT INTO POINT_TRANSACTION (driver_id, sponsor_id, performed_by_user_id, points_delta, balance_after, reason, created_at)
VALUES (910025, 900001, 910025, -@card_points, 3850 - @card_points, 'Catalog purchase, order #910005', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 10 DAY));
UPDATE DRIVER_SPONSOR SET current_points = 3850 - @card_points WHERE driver_id = 910025 AND sponsor_id = 900001;
UPDATE DRIVER SET current_points = 3850 - @card_points WHERE driver_id = 910025;

-- testdriver (900003): two awards and a shipped order, added on top of whatever balance they have now. Dated after
-- their newest existing transaction so the point history reads in order.
SET @td_base := (SELECT COALESCE(MAX(created_at), DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 30 DAY)) FROM POINT_TRANSACTION
                  WHERE driver_id = 900003 AND sponsor_id = 900001);
SET @td1 := GREATEST(DATE_ADD(@td_base, INTERVAL 1 MINUTE), DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 18 DAY));
SET @td2 := GREATEST(DATE_ADD(@td1, INTERVAL 1 MINUTE), DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 9 DAY));
SET @td3 := GREATEST(DATE_ADD(@td2, INTERVAL 1 MINUTE), DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 5 DAY));
UPDATE DRIVER_SPONSOR SET current_points = current_points + 2500 WHERE driver_id = 900003 AND sponsor_id = 900001;
INSERT INTO POINT_TRANSACTION (driver_id, sponsor_id, performed_by_user_id, points_delta, balance_after, reason, created_at)
SELECT 900003, 900001, 900002, 2500, current_points, 'Quarterly safe-driving bonus', @td1
  FROM DRIVER_SPONSOR WHERE driver_id = 900003 AND sponsor_id = 900001;
UPDATE DRIVER_SPONSOR SET current_points = current_points + 750 WHERE driver_id = 900003 AND sponsor_id = 900001;
INSERT INTO POINT_TRANSACTION (driver_id, sponsor_id, performed_by_user_id, points_delta, balance_after, reason, created_at)
SELECT 900003, 900001, 910015, 750, current_points, 'Zero idling violations this month', @td2
  FROM DRIVER_SPONSOR WHERE driver_id = 900003 AND sponsor_id = 900001;
UPDATE DRIVER_SPONSOR SET current_points = current_points - @mug_points WHERE driver_id = 900003 AND sponsor_id = 900001;
INSERT INTO CUSTOMER_ORDER (order_id, driver_id, sponsor_id, placed_by_user_id, status, total_points, total_dollar_amount, placed_at)
VALUES (910006, 900003, 900001, 900003, 'SHIPPED', @mug_points, 15.00, @td3);
INSERT INTO ORDER_ITEM (order_id, line_number, sponsor_id, product_id, quantity, unit_point_price, unit_dollar_price)
VALUES (910006, 1, 900001, 910002, 1, @mug_points, 15.00);
INSERT INTO POINT_TRANSACTION (driver_id, sponsor_id, performed_by_user_id, points_delta, balance_after, reason, created_at)
SELECT 900003, 900001, 900003, -@mug_points, current_points, 'Catalog purchase, order #910006', @td3
  FROM DRIVER_SPONSOR WHERE driver_id = 900003 AND sponsor_id = 900001;

INSERT INTO RECURRING_POINT_SCHEDULE
(driver_id, sponsor_id, created_by_user_id, points_amount, reason, frequency, next_run_at, is_active) VALUES
(910025, 900001, 910015, 300, 'Weekly on-time delivery bonus', 'WEEKLY', DATE_ADD(CURRENT_TIMESTAMP, INTERVAL 2 DAY), TRUE);

INSERT INTO NOTIFICATION (user_id, notification_type, message, is_read, created_at) VALUES
(900003, 'POINT_CHANGE', '2,500 points were added by Tiger Test Trucking: Quarterly safe-driving bonus.', FALSE, @td1),
(900003, 'POINT_CHANGE', '750 points were added by Tiger Test Trucking: Zero idling violations this month.', FALSE, @td2),
(900003, 'ORDER',        'Order #910006 has shipped: Insulated Travel Mug, 20 oz.', FALSE, @td3),
(910025, 'ORDER',        'Order #910005 was delivered: Truck Stop Gift Card, $20.', TRUE, DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 7 DAY));

INSERT INTO AUDIT_EVENT (actor_user_id, sponsor_id, driver_id, category, subject_username, entity_type, entity_id,
                         success, reason_or_details, created_at) VALUES
(900002, 900001, 910025, 'APPLICATION',  'tigerdriver2', 'DRIVER_APPLICATION', 910009, TRUE, 'Application approved: Strong safety record', DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 40 DAY)),
(900002, 900001, 900003, 'POINT_CHANGE', 'testdriver',   'POINT_TRANSACTION',  NULL,   TRUE, 'Quarterly safe-driving bonus (+2500)',       @td1),
(910015, 900001, 900003, 'POINT_CHANGE', 'testdriver',   'POINT_TRANSACTION',  NULL,   TRUE, 'Zero idling violations this month (+750)',   @td2);

-- Stage sponsor switching on the actual instructor login. Its Tiger balance stays intact.
INSERT INTO DRIVER_SPONSOR (driver_id, sponsor_id, participation_status)
VALUES (900003, 910002, 'ACTIVE')
ON DUPLICATE KEY UPDATE participation_status = 'ACTIVE';


COMMIT;
