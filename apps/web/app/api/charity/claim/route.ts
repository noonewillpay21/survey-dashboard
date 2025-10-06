import { NextRequest, NextResponse } from 'next/server'
import { z } from 'zod'
import db from '@/lib/db'
import { verifyToken } from '@/lib/auth'

const ClaimSchema = z.object({
  charityItemId: z.string().uuid(),
  claimMethod: z.enum(['lottery', 'quick_game', 'community_vote']),
  claimData: z.record(z.any()).optional(),
})

export async function POST(request: NextRequest) {
  try {
    // Verify authentication
    const token = request.cookies.get('auth_token')?.value
    if (!token) {
      return NextResponse.json(
        { success: false, message: 'Authentication required' },
        { status: 401 }
      )
    }

    const session = await verifyToken(token)
    if (!session) {
      return NextResponse.json(
        { success: false, message: 'Invalid session' },
        { status: 401 }
      )
    }

    const body = await request.json()
    const data = ClaimSchema.parse(body)

    // Check if charity item is available
    const itemResult = await db.query(
      `SELECT * FROM charity_items
       WHERE id = $1 AND status = 'available'
       AND expires_at > NOW()`,
      [data.charityItemId]
    )

    if (itemResult.rows.length === 0) {
      return NextResponse.json(
        { success: false, message: 'Charity item not available' },
        { status: 404 }
      )
    }

    const item = itemResult.rows[0]

    // Different claim logic based on method
    let claimSuccessful = false
    let pointsEarned = 10

    switch (data.claimMethod) {
      case 'lottery':
        // Random lottery - 1 in 10 chance
        claimSuccessful = Math.random() < 0.1
        pointsEarned = claimSuccessful ? 10 : 0
        break

      case 'quick_game':
        // Quick game - validate game results from claimData
        // TODO: Implement specific game logic
        claimSuccessful = data.claimData?.score > 80
        pointsEarned = claimSuccessful ? 15 : 0
        break

      case 'community_vote':
        // Community vote handled separately via nominations
        return NextResponse.json(
          { success: false, message: 'Use nomination system for community votes' },
          { status: 400 }
        )
    }

    // Create claim record
    const claimResult = await db.query(
      `INSERT INTO charity_claims (
        charity_item_id,
        user_id,
        claim_method,
        claim_data,
        allocation_points_earned,
        successful
      ) VALUES ($1, $2, $3, $4, $5, $6)
      RETURNING *`,
      [
        data.charityItemId,
        session.userId,
        data.claimMethod,
        JSON.stringify(data.claimData || {}),
        pointsEarned,
        claimSuccessful,
      ]
    )

    // If successful, update charity item
    if (claimSuccessful) {
      await db.query(
        `UPDATE charity_items
         SET status = 'claimed',
             claimed_by = $1,
             claimed_at = NOW(),
             claim_method = $2
         WHERE id = $3`,
        [session.userId, data.claimMethod, data.charityItemId]
      )
    }

    return NextResponse.json({
      success: true,
      claim: {
        successful: claimSuccessful,
        pointsEarned,
        redemptionCode: claimSuccessful ? item.redemption_code : null,
        itemName: claimSuccessful ? item.item_name : null,
      },
    })
  } catch (error) {
    if (error instanceof z.ZodError) {
      return NextResponse.json(
        { success: false, errors: error.errors },
        { status: 400 }
      )
    }

    console.error('Claim error:', error)
    return NextResponse.json(
      { success: false, message: 'Claim failed' },
      { status: 500 }
    )
  }
}
