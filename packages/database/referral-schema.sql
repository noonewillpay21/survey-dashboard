-- Referral System Schema Extension
-- Run this after the base schema.sql

-- Add referral fields to users table
ALTER TABLE users
ADD COLUMN referral_code VARCHAR(20) UNIQUE,
ADD COLUMN referred_by_code VARCHAR(20),
ADD COLUMN referral_count INTEGER DEFAULT 0,
ADD COLUMN total_score INTEGER DEFAULT 0,
ADD COLUMN allocation_points DECIMAL(18,8) DEFAULT 0;

-- Create referrals tracking table
CREATE TABLE referrals (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    referrer_id UUID REFERENCES users(id) ON DELETE CASCADE,
    referrer_code VARCHAR(20) NOT NULL,
    referred_id UUID REFERENCES users(id) ON DELETE CASCADE,
    referred_email VARCHAR(255) NOT NULL,
    referred_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    survey_completed BOOLEAN DEFAULT FALSE,
    survey_score INTEGER,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create user accounts table (for authentication)
CREATE TABLE user_accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES users(id) ON DELETE CASCADE UNIQUE,
    username VARCHAR(50) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    last_login TIMESTAMP WITH TIME ZONE,
    login_count INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create allocation snapshots table
CREATE TABLE allocation_snapshots (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    snapshot_date TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    referral_count INTEGER DEFAULT 0,
    total_score INTEGER DEFAULT 0,
    referred_total_score INTEGER DEFAULT 0,
    allocation_points DECIMAL(18,8) DEFAULT 0,
    rank INTEGER,
    metadata JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create leaderboard view
CREATE OR REPLACE VIEW leaderboard AS
SELECT
    u.id,
    u.email,
    u.referral_code,
    u.referral_count,
    u.total_score,
    u.allocation_points,
    COALESCE(SUM(r.survey_score), 0) as referred_total_score,
    COUNT(r.id) FILTER (WHERE r.survey_completed = TRUE) as completed_referrals,
    RANK() OVER (ORDER BY u.allocation_points DESC) as rank
FROM users u
LEFT JOIN referrals r ON u.id = r.referrer_id
GROUP BY u.id, u.email, u.referral_code, u.referral_count, u.total_score, u.allocation_points
ORDER BY u.allocation_points DESC;

-- Create allocation calculation function
CREATE OR REPLACE FUNCTION calculate_allocation_points(
    user_score INTEGER,
    referral_count INTEGER,
    referred_scores INTEGER
) RETURNS DECIMAL(18,8) AS $$
DECLARE
    base_points DECIMAL(18,8);
    referral_bonus DECIMAL(18,8);
    score_bonus DECIMAL(18,8);
    total_points DECIMAL(18,8);
BEGIN
    -- Base points from personal score (0-300 points, each question worth 100)
    base_points := user_score::DECIMAL;

    -- Referral bonus (50 points per successful referral)
    referral_bonus := referral_count * 50;

    -- Score bonus from referred users (10% of their scores)
    score_bonus := referred_scores * 0.1;

    -- Total allocation points
    total_points := base_points + referral_bonus + score_bonus;

    RETURN total_points;
END;
$$ LANGUAGE plpgsql;

-- Create trigger to update allocation points
CREATE OR REPLACE FUNCTION update_user_allocation()
RETURNS TRIGGER AS $$
DECLARE
    referred_scores INTEGER;
BEGIN
    -- Calculate total scores from referrals
    SELECT COALESCE(SUM(survey_score), 0) INTO referred_scores
    FROM referrals
    WHERE referrer_id = NEW.id AND survey_completed = TRUE;

    -- Update allocation points
    NEW.allocation_points := calculate_allocation_points(
        NEW.total_score,
        NEW.referral_count,
        referred_scores
    );

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_update_allocation
    BEFORE UPDATE ON users
    FOR EACH ROW
    WHEN (OLD.total_score IS DISTINCT FROM NEW.total_score
          OR OLD.referral_count IS DISTINCT FROM NEW.referral_count)
    EXECUTE FUNCTION update_user_allocation();

-- Create function to generate unique referral code
CREATE OR REPLACE FUNCTION generate_referral_code()
RETURNS VARCHAR(20) AS $$
DECLARE
    new_code VARCHAR(20);
    code_exists BOOLEAN;
BEGIN
    LOOP
        -- Generate code: 4 chars from email + 6 random chars
        new_code := UPPER(
            SUBSTRING(MD5(RANDOM()::TEXT) FROM 1 FOR 10)
        );

        -- Check if code exists
        SELECT EXISTS(SELECT 1 FROM users WHERE referral_code = new_code) INTO code_exists;

        EXIT WHEN NOT code_exists;
    END LOOP;

    RETURN new_code;
END;
$$ LANGUAGE plpgsql;

-- Create trigger to auto-generate referral code
CREATE OR REPLACE FUNCTION auto_generate_referral_code()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.referral_code IS NULL THEN
        NEW.referral_code := generate_referral_code();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_auto_referral_code
    BEFORE INSERT ON users
    FOR EACH ROW
    EXECUTE FUNCTION auto_generate_referral_code();

-- Create indexes for performance
CREATE INDEX idx_referrals_referrer_id ON referrals(referrer_id);
CREATE INDEX idx_referrals_referred_id ON referrals(referred_id);
CREATE INDEX idx_referrals_referrer_code ON referrals(referrer_code);
CREATE INDEX idx_users_referral_code ON users(referral_code);
CREATE INDEX idx_users_referred_by_code ON users(referred_by_code);
CREATE INDEX idx_users_allocation_points ON users(allocation_points DESC);
CREATE INDEX idx_allocation_snapshots_date ON allocation_snapshots(snapshot_date DESC);

-- Create function to create daily snapshot
CREATE OR REPLACE FUNCTION create_allocation_snapshot()
RETURNS void AS $$
BEGIN
    INSERT INTO allocation_snapshots (
        user_id,
        referral_count,
        total_score,
        referred_total_score,
        allocation_points,
        rank,
        metadata
    )
    SELECT
        id,
        referral_count,
        total_score,
        (SELECT COALESCE(SUM(survey_score), 0) FROM referrals WHERE referrer_id = users.id),
        allocation_points,
        (SELECT COUNT(*) + 1 FROM users u2 WHERE u2.allocation_points > users.allocation_points),
        jsonb_build_object(
            'email', email,
            'region', region,
            'verified', phone_verified
        )
    FROM users
    WHERE total_score > 0 OR referral_count > 0;
END;
$$ LANGUAGE plpgsql;

-- Sample data for testing (optional, remove in production)
-- INSERT INTO users (email, phone, region, total_score, referral_count) VALUES
-- ('alice@example.com', '1234567890', 'DC', 250, 5),
-- ('bob@example.com', '2345678901', 'VA', 200, 3),
-- ('carol@example.com', '3456789012', 'MD', 180, 8);

COMMENT ON TABLE referrals IS 'Tracks referral relationships between users';
COMMENT ON TABLE allocation_snapshots IS 'Historical snapshots of allocation points for tracking';
COMMENT ON COLUMN users.referral_code IS 'Unique code for user to share with others';
COMMENT ON COLUMN users.referred_by_code IS 'Code of the user who referred this person';
COMMENT ON COLUMN users.allocation_points IS 'Calculated points for token allocation';
