import { NextRequest, NextResponse } from 'next/server'
import { z } from 'zod'
import db from '@/lib/db'
import { verifyToken } from '@/lib/auth'

const PurchaseSchema = z.object({
  packageId: z.string().uuid(),
  paymentMethod: z.enum(['bitcoin', 'lightning', 'card']),
  paymentTxId: z.string().optional(),
})

export async function POST(request: NextRequest) {
  try {
    // Verify user authentication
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
    const data = PurchaseSchema.parse(body)

    // Get package details
    const packageResult = await db.query(
      'SELECT * FROM packages WHERE id = $1 AND active = TRUE',
      [data.packageId]
    )

    if (packageResult.rows.length === 0) {
      return NextResponse.json(
        { success: false, message: 'Package not found or inactive' },
        { status: 404 }
      )
    }

    const pkg = packageResult.rows[0]

    // Check if max redemptions reached
    if (pkg.max_redemptions && pkg.current_redemptions >= pkg.max_redemptions) {
      return NextResponse.json(
        { success: false, message: 'Package sold out' },
        { status: 400 }
      )
    }

    // TODO: Verify payment based on payment method
    // For now, we'll assume payment is verified

    // Create purchase record (triggers will handle charity generation)
    const purchaseResult = await db.query(
      `INSERT INTO package_purchases (
        package_id,
        business_id,
        user_id,
        purchase_price,
        payment_method,
        payment_tx_id,
        contributes_to_charity,
        allocation_points_earned
      ) VALUES ($1, $2, $3, $4, $5, $6, TRUE, 25)
      RETURNING *`,
      [
        data.packageId,
        pkg.business_id,
        session.userId,
        pkg.mates_price,
        data.paymentMethod,
        data.paymentTxId || null,
      ]
    )

    const purchase = purchaseResult.rows[0]

    // Award allocation points to user
    await db.query(
      'UPDATE users SET allocation_points = allocation_points + $1 WHERE id = $2',
      [25, session.userId]
    )

    // Check if a charity item was generated (check package's charity_counter)
    const updatedPkg = await db.query(
      'SELECT charity_counter, charity_threshold FROM packages WHERE id = $1',
      [data.packageId]
    )

    const charityGenerated = updatedPkg.rows[0].charity_counter === 0 // Counter resets to 0 when charity is generated

    return NextResponse.json({
      success: true,
      purchase: {
        id: purchase.id,
        redemptionCode: purchase.redemption_code,
        packageName: pkg.package_name,
        price: purchase.purchase_price,
        charityGenerated,
      },
    })
  } catch (error) {
    if (error instanceof z.ZodError) {
      return NextResponse.json(
        { success: false, errors: error.errors },
        { status: 400 }
      )
    }

    console.error('Purchase error:', error)
    return NextResponse.json(
      { success: false, message: 'Purchase failed' },
      { status: 500 }
    )
  }
}
