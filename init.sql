CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

CREATE TABLE assets (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    asset_code VARCHAR(50) UNIQUE NOT NULL,
    name VARCHAR(120) NOT NULL,
    sector VARCHAR(50) NOT NULL,
    plant_location VARCHAR(100) NOT NULL,
    status VARCHAR(30) NOT NULL,
    risk_score INT NOT NULL,
    last_updated TIMESTAMP DEFAULT NOW()
);

CREATE TABLE telemetry_readings (
    id SERIAL PRIMARY KEY,
    asset_id UUID REFERENCES assets(id),
    recorded_at TIMESTAMP NOT NULL,
    temperature_c DOUBLE PRECISION,
    vibration_mm_s DOUBLE PRECISION,
    pressure_bar DOUBLE PRECISION,
    cycle_time_sec DOUBLE PRECISION
);

CREATE TABLE maintenance_sops (
    id SERIAL PRIMARY KEY,
    asset_code VARCHAR(50) NOT NULL,
    doc_title VARCHAR(150) NOT NULL,
    section_ref VARCHAR(50) NOT NULL,
    content TEXT NOT NULL
);

CREATE TABLE ai_alerts (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    asset_id UUID REFERENCES assets(id),
    severity VARCHAR(20) NOT NULL,
    summary TEXT NOT NULL,
    root_cause TEXT NOT NULL,
    recommended_action TEXT NOT NULL,
    citation VARCHAR(150) NOT NULL,
    confidence_score DOUBLE PRECISION NOT NULL,
    acknowledged BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT NOW()
);

INSERT INTO assets (id, asset_code, name, sector, plant_location, status, risk_score) VALUES
('11111111-1111-1111-1111-111111111111', 'OG-PUMP-402', 'Crude Booster Pump P-402', 'Oil & Gas', 'Houston Refinery - Unit 4', 'Critical', 89),
('22222222-2222-2222-2222-222222222222', 'OG-COMP-108', 'Gas Compressor C-108', 'Oil & Gas', 'Permian Gathering Station', 'Warning', 64),
('33333333-3333-3333-3333-333333333333', 'AU-WELD-09', 'Robotic Spot Welder R-09', 'Automotive', 'Detroit Body Shop - Line 2', 'Critical', 84),
('44444444-4444-4444-4444-444444444444', 'AU-TORQ-14', 'Chassis Torque Spindle T-14', 'Automotive', 'Detroit Assembly - Bay 7', 'Healthy', 18);

INSERT INTO telemetry_readings (asset_id, recorded_at, temperature_c, vibration_mm_s, pressure_bar, cycle_time_sec) VALUES
('11111111-1111-1111-1111-111111111111', NOW() - INTERVAL '3 hours', 78.2, 4.1, 42.0, NULL),
('11111111-1111-1111-1111-111111111111', NOW() - INTERVAL '2 hours', 84.5, 6.3, 39.5, NULL),
('11111111-1111-1111-1111-111111111111', NOW() - INTERVAL '1 hour',  92.1, 8.9, 35.2, NULL),
('33333333-3333-3333-3333-333333333333', NOW() - INTERVAL '3 hours', 61.0, 2.2, 6.4, 41.2),
('33333333-3333-3333-3333-333333333333', NOW() - INTERVAL '2 hours', 68.4, 3.8, 5.9, 44.8),
('33333333-3333-3333-3333-333333333333', NOW() - INTERVAL '1 hour',  74.9, 5.4, 5.3, 49.5);

INSERT INTO maintenance_sops (asset_code, doc_title, section_ref, content) VALUES
('OG-PUMP-402', 'API-610 Centrifugal Pump Manual', 'Sec 4.2 - Bearing & Seal Wear', 'If vibration exceeds 7.5 mm/s alongside discharge pressure drop >10% and bearing temp >90C, suspect mechanical seal degradation or inboard bearing wear. Reduce load by 20% and inspect lube oil.'),
('AU-WELD-09', 'FANUC R-2000iC Weld Cell SOP', 'Sec 7.1 - Electrode Cap & Cooling', 'Cycle time drift above 47s with rising servo temp >72C indicates copper electrode tip mushrooming or cooling water flow drop. Trigger tip dress cycle and verify chiller pressure.');

INSERT INTO ai_alerts (asset_id, severity, summary, root_cause, recommended_action, citation, confidence_score) VALUES
('11111111-1111-1111-1111-111111111111', 'CRITICAL', 'Rapid vibration surge (8.9 mm/s) + discharge pressure drop on P-402', 'Early inboard bearing wear combined with mechanical seal leakage', 'Throttle flow by 20%, switch standby pump P-402B, and schedule seal inspection within 6 hours.', 'API-610 Centrifugal Pump Manual (Sec 4.2)', 0.92),
('33333333-3333-3333-3333-333333333333', 'HIGH', 'Spot weld cycle time spike (+8.3s) causing Line-2 bottleneck', 'Electrode tip wear increasing weld resistance and servo heating', 'Run automated tip-dresser immediately and check cooling loop pressure.', 'FANUC R-2000iC Weld Cell SOP (Sec 7.1)', 0.89);