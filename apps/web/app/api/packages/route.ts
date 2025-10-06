import { NextRequest, NextResponse } from 'next/server'
import db from '@/lib/db'

export async function GET(request: NextRequest) {
  try {
    const { searchParams } = new URL(request.url)
    const category = searchParams.get('category')
    const region = searchParams.get('region')
    const businessId = searchParams.get('businessId')

    let query = `
      SELECT * FROM marketplace_packages
      WHERE 1=1
    `
    const params: any[] = []
    let paramCount = 1

    if (category) {
      query += ` AND category = $${paramCount}`
      params.push(category)
      paramCount++
    }

    if (region) {
      query += ` AND region = $${paramCount}`
      params.push(region)
      paramCount++
    }

    if (businessId) {
      query += ` AND business_id = $${paramCount}`
      params.push(businessId)
      paramCount++
    }

    query += ` ORDER BY created_at DESC`

    const result = await db.query(query, params)

    return NextResponse.json({
      success: true,
      packages: result.rows,
    })
  } catch (error) {
    console.error('Error fetching packages:', error)
    return NextResponse.json(
      { success: false, message: 'Failed to fetch packages' },
      { status: 500 }
    )
  }
}

export async function POST(request: NextRequest) {
  try {
    // TODO: Add authentication check - only verified partners can create packages
    const body = await request.json()

    const result = await db.query(
      `INSERT INTO packages (
        business_id,
        package_name,
        description,
        category,
        regular_price,
        mates_price,
        generates_charity,
        charity_threshold,
        max_redemptions,
        expires_at,
        active
      ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, TRUE)
      RETURNING *`,
      [
        body.businessId,
        body.packageName,
        body.description,
        body.category,
        body.regularPrice,
        body.matesPrice,
        body.generatesCharity ?? true,
        body.charityThreshold ?? 5,
        body.maxRedemptions || null,
        body.expiresAt || null,
      ]
    )

    return NextResponse.json({
      success: true,
      package: result.rows[0],
    })
  } catch (error) {
    console.error('Error creating package:', error)
    return NextResponse.json(
      { success: false, message: 'Failed to create package' },
      { status: 500 }
    )
  }
}
