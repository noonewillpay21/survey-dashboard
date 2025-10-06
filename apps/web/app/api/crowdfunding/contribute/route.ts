import { NextRequest, NextResponse } from 'next/server'
import { z } from 'zod'
import db from '@/lib/db'
import { verifyToken } from '@/lib/auth'

const ContributionSchema = z.object({
  crowdfundId: z.string().uuid(),
  amount: z.number().min(0.01),
  paymentMethod: z.enum(['bitcoin', 'lightning', 'card']),
  paymentTxId: z.string().optional(),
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
    const data = ContributionSchema.parse(body)

    // Check if crowdfunding is active
    const crowdfundResult = await db.query(
      `SELECT * FROM delivery_crowdfunding
       WHERE id = $1 AND status = 'active'
       AND expires_at > NOW()`,
      [data.crowdfundId]
    )

    if (crowdfundResult.rows.length === 0) {
      return NextResponse.json(
        { success: false, message: 'Crowdfunding not found or inactive' },
        { status: 404 }
      )
    }

    const crowdfund = crowdfundResult.rows[0]

    // TODO: Verify payment based on payment method
    // For now, assume payment is verified

    // Create contribution (trigger will handle points and goal checking)
    const contributionResult = await db.query(
      `INSERT INTO crowdfunding_contributions (
        crowdfund_id,
        user_id,
        amount,
        payment_method,
        payment_tx_id
      ) VALUES ($1, $2, $3, $4, $5)
      RETURNING *`,
      [
        data.crowdfundId,
        session.userId,
        data.amount,
        data.paymentMethod,
        data.paymentTxId || null,
      ]
    )

    const contribution = contributionResult.rows[0]

    // Get updated crowdfunding status
    const updatedCrowdfund = await db.query(
      'SELECT * FROM delivery_crowdfunding WHERE id = $1',
      [data.crowdfundId]
    )

    const updated = updatedCrowdfund.rows[0]
    const fundingPercentage = (updated.raised_amount / updated.goal_amount) * 100
    const goalReached = updated.status === 'funded'

    return NextResponse.json({
      success: true,
      contribution: {
        id: contribution.id,
        amount: contribution.amount,
        pointsEarned: contribution.allocation_points_earned,
      },
      crowdfund: {
        raisedAmount: updated.raised_amount,
        goalAmount: updated.goal_amount,
        fundingPercentage,
        goalReached,
      },
    })
  } catch (error) {
    if (error instanceof z.ZodError) {
      return NextResponse.json(
        { success: false, errors: error.errors },
        { status: 400 }
      )
    }

    console.error('Contribution error:', error)
    return NextResponse.json(
      { success: false, message: 'Contribution failed' },
      { status: 500 }
    )
  }
}
