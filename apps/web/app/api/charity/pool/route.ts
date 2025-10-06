import { NextRequest, NextResponse } from 'next/server'
import db from '@/lib/db'

export async function GET(request: NextRequest) {
  try {
    const { searchParams } = new URL(request.url)
    const region = searchParams.get('region')

    let query = `SELECT * FROM charity_pool WHERE 1=1`
    const params: any[] = []
    let paramCount = 1

    if (region) {
      query += ` AND region = $${paramCount}`
      params.push(region)
      paramCount++
    }

    query += ` ORDER BY created_at DESC`

    const result = await db.query(query, params)

    // Get stats
    const statsResult = await db.query(`
      SELECT
        COUNT(*) as total_available,
        SUM(item_value) as total_value,
        COUNT(DISTINCT business_id) as participating_businesses
      FROM charity_items
      WHERE status = 'available'
    `)

    return NextResponse.json({
      success: true,
      charityItems: result.rows,
      stats: statsResult.rows[0],
    })
  } catch (error) {
    console.error('Error fetching charity pool:', error)
    return NextResponse.json(
      { success: false, message: 'Failed to fetch charity pool' },
      { status: 500 }
    )
  }
}
