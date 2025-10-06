-- Circular Economy Schema
-- Business Partnerships, Mates Rates Packages, Charitable Distribution

-- ============================================================================
-- BUSINESS PARTNERS
-- ============================================================================

CREATE TABLE IF NOT EXISTS business_partners (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    business_name VARCHAR(255) NOT NULL,
    business_type VARCHAR(100), -- restaurant, service, retail, etc.
    description TEXT,
    contact_name VARCHAR(255),
    contact_email VARCHAR(255) NOT NULL,
    contact_phone VARCHAR(20),
    address TEXT,
    region VARCHAR(50), -- DC, MD, VA, OTHER
    logo_url TEXT,
    website_url TEXT,

    -- Charity settings
    charity_ratio DECIMAL(5,2) DEFAULT 5.0, -- 5:1 ratio (5 sales = 1 free)
    charity_enabled BOOLEAN DEFAULT TRUE,

    -- Bitcoin acceptance
    bitcoin_address VARCHAR(255),
    lightning_address VARCHAR(255),

    -- Status
    verified BOOLEAN DEFAULT FALSE,
    active BOOLEAN DEFAULT TRUE,
    joined_at TIMESTAMP DEFAULT NOW(),

    -- Stats (updated via triggers)
    total_packages INTEGER DEFAULT 0,
    total_sales INTEGER DEFAULT 0,
    total_revenue DECIMAL(18,2) DEFAULT 0,
    charity_items_generated INTEGER DEFAULT 0,

    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_business_partners_region ON business_partners(region);
CREATE INDEX idx_business_partners_active ON business_partners(active, verified);

-- ============================================================================
-- MATES RATES PACKAGES
-- ============================================================================

CREATE TABLE IF NOT EXISTS packages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    business_id UUID REFERENCES business_partners(id) ON DELETE CASCADE,

    -- Package details
    package_name VARCHAR(255) NOT NULL,
    description TEXT,
    image_url TEXT,
    category VARCHAR(100), -- meal, service, bulk, subscription, vip

    -- Pricing
    regular_price DECIMAL(10,2) NOT NULL,
    mates_price DECIMAL(10,2) NOT NULL,
    discount_percentage DECIMAL(5,2) GENERATED ALWAYS AS (
        ((regular_price - mates_price) / regular_price) * 100
    ) STORED,

    -- Charity generation
    generates_charity BOOLEAN DEFAULT TRUE,
    charity_threshold INTEGER DEFAULT 5, -- How many sales = 1 free
    charity_counter INTEGER DEFAULT 0, -- Tracks progress toward next free item

    -- Availability
    active BOOLEAN DEFAULT TRUE,
    max_redemptions INTEGER, -- NULL = unlimited
    current_redemptions INTEGER DEFAULT 0,
    expires_at TIMESTAMP,

    -- Stats
    total_purchases INTEGER DEFAULT 0,
    total_revenue DECIMAL(18,2) DEFAULT 0,
    charity_generated INTEGER DEFAULT 0,

    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_packages_business ON packages(business_id);
CREATE INDEX idx_packages_active ON packages(active);
CREATE INDEX idx_packages_category ON packages(category);

-- ============================================================================
-- PACKAGE PURCHASES
-- ============================================================================

CREATE TABLE IF NOT EXISTS package_purchases (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    package_id UUID REFERENCES packages(id),
    business_id UUID REFERENCES business_partners(id),
    user_id UUID REFERENCES users(id),

    -- Purchase details
    purchase_price DECIMAL(10,2) NOT NULL,
    payment_method VARCHAR(50), -- bitcoin, lightning, card
    payment_tx_id VARCHAR(255), -- Transaction ID for verification

    -- Redemption
    redemption_code VARCHAR(20) UNIQUE NOT NULL,
    redeemed BOOLEAN DEFAULT FALSE,
    redeemed_at TIMESTAMP,

    -- Charity contribution
    contributes_to_charity BOOLEAN DEFAULT TRUE,

    -- Allocation points
    allocation_points_earned DECIMAL(10,2) DEFAULT 25, -- Base points for purchase

    purchased_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_purchases_user ON package_purchases(user_id);
CREATE INDEX idx_purchases_package ON package_purchases(package_id);
CREATE INDEX idx_purchases_redemption ON package_purchases(redemption_code);

-- ============================================================================
-- CHARITY ITEMS
-- ============================================================================

CREATE TABLE IF NOT EXISTS charity_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    package_id UUID REFERENCES packages(id),
    business_id UUID REFERENCES business_partners(id),

    -- Item details
    item_name VARCHAR(255) NOT NULL,
    item_value DECIMAL(10,2), -- Approximate value
    description TEXT,

    -- Status
    status VARCHAR(50) DEFAULT 'available', -- available, claimed, redeemed, expired

    -- Claiming
    claimed_by UUID REFERENCES users(id),
    claimed_at TIMESTAMP,
    claim_method VARCHAR(50), -- lottery, gamification, community_vote, direct

    -- Redemption
    redemption_code VARCHAR(20) UNIQUE,
    redeemed BOOLEAN DEFAULT FALSE,
    redeemed_at TIMESTAMP,

    -- Delivery
    requires_delivery BOOLEAN DEFAULT FALSE,
    delivery_funded BOOLEAN DEFAULT FALSE,
    delivery_crowdfund_id UUID, -- References delivery_crowdfunding
    delivery_address TEXT,

    -- Expiration
    expires_at TIMESTAMP DEFAULT (NOW() + INTERVAL '7 days'),

    -- Metadata
    generation_trigger_purchase_id UUID REFERENCES package_purchases(id),
    metadata JSONB, -- Additional data for gamification, voting, etc.

    created_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_charity_items_status ON charity_items(status);
CREATE INDEX idx_charity_items_business ON charity_items(business_id);
CREATE INDEX idx_charity_items_claimed_by ON charity_items(claimed_by);

-- ============================================================================
-- CHARITY CLAIMS
-- ============================================================================

CREATE TABLE IF NOT EXISTS charity_claims (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    charity_item_id UUID REFERENCES charity_items(id),
    user_id UUID REFERENCES users(id),

    -- Claim details
    claim_method VARCHAR(50) NOT NULL, -- lottery, quick_game, community_vote
    claim_data JSONB, -- Game results, votes, etc.

    -- Points awarded
    allocation_points_earned DECIMAL(10,2) DEFAULT 10,

    -- Status
    successful BOOLEAN DEFAULT TRUE,

    claimed_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_charity_claims_user ON charity_claims(user_id);
CREATE INDEX idx_charity_claims_item ON charity_claims(charity_item_id);

-- ============================================================================
-- DELIVERY CROWDFUNDING
-- ============================================================================

CREATE TABLE IF NOT EXISTS delivery_crowdfunding (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    charity_item_id UUID REFERENCES charity_items(id) UNIQUE,

    -- Crowdfunding details
    goal_amount DECIMAL(10,2) NOT NULL, -- Delivery cost
    raised_amount DECIMAL(10,2) DEFAULT 0,
    contributor_count INTEGER DEFAULT 0,

    -- Delivery details
    delivery_address TEXT NOT NULL,
    delivery_instructions TEXT,
    delivery_service VARCHAR(100), -- uber_eats, doordash, etc.

    -- Status
    status VARCHAR(50) DEFAULT 'active', -- active, funded, cancelled, completed
    funded_at TIMESTAMP,
    delivered_at TIMESTAMP,

    -- Allocation bonus for contributors
    bonus_points_pool DECIMAL(10,2) DEFAULT 50, -- Split among contributors

    created_at TIMESTAMP DEFAULT NOW(),
    expires_at TIMESTAMP DEFAULT (NOW() + INTERVAL '24 hours')
);

CREATE INDEX idx_crowdfunding_status ON delivery_crowdfunding(status);
CREATE INDEX idx_crowdfunding_item ON delivery_crowdfunding(charity_item_id);

-- ============================================================================
-- CROWDFUNDING CONTRIBUTIONS
-- ============================================================================

CREATE TABLE IF NOT EXISTS crowdfunding_contributions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    crowdfund_id UUID REFERENCES delivery_crowdfunding(id),
    user_id UUID REFERENCES users(id),

    -- Contribution
    amount DECIMAL(10,2) NOT NULL,
    payment_method VARCHAR(50),
    payment_tx_id VARCHAR(255),

    -- Rewards
    allocation_points_earned DECIMAL(10,2) DEFAULT 0, -- Calculated based on % of goal

    contributed_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_contributions_crowdfund ON crowdfunding_contributions(crowdfund_id);
CREATE INDEX idx_contributions_user ON crowdfunding_contributions(user_id);

-- ============================================================================
-- CHARITY NOMINATIONS
-- ============================================================================

CREATE TABLE IF NOT EXISTS charity_nominations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    charity_item_id UUID REFERENCES charity_items(id),
    nominator_id UUID REFERENCES users(id),

    -- Nominee details
    nominee_name VARCHAR(255),
    nominee_contact TEXT, -- Phone, location, etc.
    reason TEXT NOT NULL,

    -- Voting
    votes_count INTEGER DEFAULT 0,
    vote_threshold INTEGER DEFAULT 10, -- Votes needed to win

    -- Status
    status VARCHAR(50) DEFAULT 'active', -- active, won, expired
    won BOOLEAN DEFAULT FALSE,

    created_at TIMESTAMP DEFAULT NOW(),
    expires_at TIMESTAMP DEFAULT (NOW() + INTERVAL '48 hours')
);

CREATE INDEX idx_nominations_item ON charity_nominations(charity_item_id);
CREATE INDEX idx_nominations_status ON charity_nominations(status);

-- ============================================================================
-- NOMINATION VOTES
-- ============================================================================

CREATE TABLE IF NOT EXISTS nomination_votes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    nomination_id UUID REFERENCES charity_nominations(id),
    voter_id UUID REFERENCES users(id),

    -- Prevent duplicate voting
    UNIQUE(nomination_id, voter_id),

    voted_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_votes_nomination ON nomination_votes(nomination_id);
CREATE INDEX idx_votes_voter ON nomination_votes(voter_id);

-- ============================================================================
-- FUNCTIONS
-- ============================================================================

-- Generate unique redemption code
CREATE OR REPLACE FUNCTION generate_redemption_code()
RETURNS VARCHAR(20) AS $$
DECLARE
    chars TEXT := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; -- No confusing chars
    result TEXT := '';
    i INTEGER;
BEGIN
    FOR i IN 1..10 LOOP
        result := result || substr(chars, floor(random() * length(chars) + 1)::integer, 1);
    END LOOP;
    RETURN result;
END;
$$ LANGUAGE plpgsql;

-- Auto-generate redemption code on purchase
CREATE OR REPLACE FUNCTION auto_generate_purchase_code()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.redemption_code IS NULL THEN
        NEW.redemption_code := generate_redemption_code();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_auto_purchase_code
    BEFORE INSERT ON package_purchases
    FOR EACH ROW
    EXECUTE FUNCTION auto_generate_purchase_code();

-- Check if charity item should be generated after purchase
CREATE OR REPLACE FUNCTION check_charity_generation()
RETURNS TRIGGER AS $$
DECLARE
    pkg_record RECORD;
    charity_item_id UUID;
BEGIN
    -- Get package details
    SELECT * INTO pkg_record FROM packages WHERE id = NEW.package_id;

    -- Only proceed if charity is enabled
    IF pkg_record.generates_charity AND NEW.contributes_to_charity THEN
        -- Increment charity counter
        UPDATE packages
        SET charity_counter = charity_counter + 1
        WHERE id = NEW.package_id;

        -- Check if threshold reached
        IF (pkg_record.charity_counter + 1) >= pkg_record.charity_threshold THEN
            -- Generate charity item
            INSERT INTO charity_items (
                package_id,
                business_id,
                item_name,
                item_value,
                description,
                redemption_code,
                generation_trigger_purchase_id
            ) VALUES (
                NEW.package_id,
                NEW.business_id,
                pkg_record.package_name || ' - Free',
                pkg_record.mates_price,
                'Charity item generated from ' || pkg_record.charity_threshold || ' purchases',
                generate_redemption_code(),
                NEW.id
            ) RETURNING id INTO charity_item_id;

            -- Reset counter
            UPDATE packages
            SET charity_counter = 0,
                charity_generated = charity_generated + 1
            WHERE id = NEW.package_id;

            -- Update business stats
            UPDATE business_partners
            SET charity_items_generated = charity_items_generated + 1
            WHERE id = NEW.business_id;
        END IF;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_charity_generation
    AFTER INSERT ON package_purchases
    FOR EACH ROW
    EXECUTE FUNCTION check_charity_generation();

-- Update package stats on purchase
CREATE OR REPLACE FUNCTION update_package_stats()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE packages
    SET total_purchases = total_purchases + 1,
        total_revenue = total_revenue + NEW.purchase_price,
        current_redemptions = current_redemptions + 1
    WHERE id = NEW.package_id;

    UPDATE business_partners
    SET total_sales = total_sales + 1,
        total_revenue = total_revenue + NEW.purchase_price
    WHERE id = NEW.business_id;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_update_package_stats
    AFTER INSERT ON package_purchases
    FOR EACH ROW
    EXECUTE FUNCTION update_package_stats();

-- Award allocation points for crowdfunding contributions
CREATE OR REPLACE FUNCTION award_crowdfunding_points()
RETURNS TRIGGER AS $$
DECLARE
    crowdfund_record RECORD;
    points_to_award DECIMAL(10,2);
BEGIN
    -- Get crowdfunding details
    SELECT * INTO crowdfund_record FROM delivery_crowdfunding WHERE id = NEW.crowdfund_id;

    -- Calculate points based on contribution percentage
    points_to_award := (NEW.amount / crowdfund_record.goal_amount) * crowdfund_record.bonus_points_pool;

    -- Update contribution record
    UPDATE crowdfunding_contributions
    SET allocation_points_earned = points_to_award
    WHERE id = NEW.id;

    -- Award points to user
    UPDATE users
    SET allocation_points = allocation_points + points_to_award
    WHERE id = NEW.user_id;

    -- Update crowdfunding totals
    UPDATE delivery_crowdfunding
    SET raised_amount = raised_amount + NEW.amount,
        contributor_count = contributor_count + 1
    WHERE id = NEW.crowdfund_id;

    -- Check if goal reached
    IF (crowdfund_record.raised_amount + NEW.amount) >= crowdfund_record.goal_amount THEN
        UPDATE delivery_crowdfunding
        SET status = 'funded',
            funded_at = NOW()
        WHERE id = NEW.crowdfund_id;

        UPDATE charity_items
        SET delivery_funded = TRUE
        WHERE id = crowdfund_record.charity_item_id;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_award_crowdfunding_points
    AFTER INSERT ON crowdfunding_contributions
    FOR EACH ROW
    EXECUTE FUNCTION award_crowdfunding_points();

-- Update nomination vote count
CREATE OR REPLACE FUNCTION update_nomination_votes()
RETURNS TRIGGER AS $$
DECLARE
    nom_record RECORD;
BEGIN
    -- Increment vote count
    UPDATE charity_nominations
    SET votes_count = votes_count + 1
    WHERE id = NEW.nomination_id
    RETURNING * INTO nom_record;

    -- Check if threshold reached
    IF nom_record.votes_count >= nom_record.vote_threshold THEN
        -- Mark nomination as won
        UPDATE charity_nominations
        SET status = 'won',
            won = TRUE
        WHERE id = NEW.nomination_id;

        -- Claim charity item for nominee
        UPDATE charity_items
        SET status = 'claimed',
            claim_method = 'community_vote',
            claimed_at = NOW()
        WHERE id = nom_record.charity_item_id;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_update_nomination_votes
    AFTER INSERT ON nomination_votes
    FOR EACH ROW
    EXECUTE FUNCTION update_nomination_votes();

-- Award points for claiming charity items
CREATE OR REPLACE FUNCTION award_claim_points()
RETURNS TRIGGER AS $$
BEGIN
    -- Award points to claimer
    UPDATE users
    SET allocation_points = allocation_points + NEW.allocation_points_earned
    WHERE id = NEW.user_id;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_award_claim_points
    AFTER INSERT ON charity_claims
    FOR EACH ROW
    EXECUTE FUNCTION award_claim_points();

-- ============================================================================
-- VIEWS
-- ============================================================================

-- Business partner statistics view
CREATE OR REPLACE VIEW business_stats AS
SELECT
    bp.id,
    bp.business_name,
    bp.business_type,
    bp.region,
    bp.charity_ratio,
    bp.total_packages,
    bp.total_sales,
    bp.total_revenue,
    bp.charity_items_generated,
    COUNT(DISTINCT p.id) as active_packages,
    COALESCE(SUM(p.total_purchases), 0) as package_purchases,
    COALESCE(AVG(p.discount_percentage), 0) as avg_discount,
    bp.joined_at
FROM business_partners bp
LEFT JOIN packages p ON bp.id = p.business_id AND p.active = TRUE
GROUP BY bp.id
ORDER BY bp.total_revenue DESC;

-- Available charity items view
CREATE OR REPLACE VIEW charity_pool AS
SELECT
    ci.id,
    ci.item_name,
    ci.item_value,
    ci.status,
    ci.claim_method,
    ci.requires_delivery,
    ci.delivery_funded,
    ci.expires_at,
    bp.business_name,
    bp.region,
    CASE
        WHEN ci.expires_at < NOW() THEN TRUE
        ELSE FALSE
    END as is_expired,
    ci.created_at
FROM charity_items ci
JOIN business_partners bp ON ci.business_id = bp.id
WHERE ci.status = 'available'
ORDER BY ci.created_at DESC;

-- Active crowdfunding campaigns
CREATE OR REPLACE VIEW active_crowdfunds AS
SELECT
    dc.id,
    dc.goal_amount,
    dc.raised_amount,
    dc.contributor_count,
    (dc.raised_amount / dc.goal_amount * 100) as funding_percentage,
    dc.status,
    dc.expires_at,
    ci.item_name,
    bp.business_name,
    dc.delivery_address
FROM delivery_crowdfunding dc
JOIN charity_items ci ON dc.charity_item_id = ci.id
JOIN business_partners bp ON ci.business_id = bp.id
WHERE dc.status = 'active'
ORDER BY dc.expires_at ASC;

-- Package marketplace view
CREATE OR REPLACE VIEW marketplace_packages AS
SELECT
    p.id,
    p.package_name,
    p.description,
    p.category,
    p.regular_price,
    p.mates_price,
    p.discount_percentage,
    p.charity_threshold,
    p.charity_counter,
    CASE
        WHEN p.charity_counter >= p.charity_threshold THEN TRUE
        ELSE FALSE
    END as next_purchase_generates_charity,
    bp.business_name,
    bp.business_type,
    bp.region,
    bp.logo_url,
    p.total_purchases,
    p.active,
    p.expires_at
FROM packages p
JOIN business_partners bp ON p.business_id = bp.id
WHERE p.active = TRUE
  AND (p.max_redemptions IS NULL OR p.current_redemptions < p.max_redemptions)
  AND (p.expires_at IS NULL OR p.expires_at > NOW())
ORDER BY p.created_at DESC;

-- ============================================================================
-- INDEXES FOR PERFORMANCE
-- ============================================================================

CREATE INDEX idx_charity_items_expires ON charity_items(expires_at) WHERE status = 'available';
CREATE INDEX idx_crowdfunding_expires ON delivery_crowdfunding(expires_at) WHERE status = 'active';
CREATE INDEX idx_nominations_expires ON charity_nominations(expires_at) WHERE status = 'active';

-- ============================================================================
-- COMMENTS
-- ============================================================================

COMMENT ON TABLE business_partners IS 'Local businesses offering mates rates packages';
COMMENT ON TABLE packages IS 'Discounted packages for community members';
COMMENT ON TABLE package_purchases IS 'Purchase history with redemption tracking';
COMMENT ON TABLE charity_items IS 'Free items generated from purchase thresholds';
COMMENT ON TABLE charity_claims IS 'How users claim free charity items';
COMMENT ON TABLE delivery_crowdfunding IS 'Community-funded delivery for charity items';
COMMENT ON TABLE crowdfunding_contributions IS 'Individual crowdfunding contributions';
COMMENT ON TABLE charity_nominations IS 'Community nominations for people in need';
COMMENT ON TABLE nomination_votes IS 'Votes on charity nominations';
