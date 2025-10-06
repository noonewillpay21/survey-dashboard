import { NextRequest, NextResponse } from 'next/server'
import { z } from 'zod'
import db from '@/lib/db'

const PartnerRegistrationSchema = z.object({
  businessName: z.string().min(2, 'Business name required'),
  businessType: z.string().min(2, 'Business type required'),
  description: z.string().optional(),
  contactName: z.string().min(2, 'Contact name required'),
  contactEmail: z.string().email('Valid email required'),
  contactPhone: z.string().min(10, 'Valid phone required'),
  address: z.string().min(5, 'Address required'),
  region: z.enum(['DC', 'MD', 'VA', 'OTHER']),
  websiteUrl: z.string().url().optional().or(z.literal('')),
  charityRatio: z.number().min(2).max(100).default(5),
  bitcoinAddress: z.string().optional(),
  lightningAddress: z.string().optional(),
})

export async function POST(request: NextRequest) {
  try {
    const body = await request.json()
    const data = PartnerRegistrationSchema.parse(body)

    // Insert business partner
    const result = await db.query(
      `INSERT INTO business_partners (
        business_name,
        business_type,
        description,
        contact_name,
        contact_email,
        contact_phone,
        address,
        region,
        website_url,
        charity_ratio,
        bitcoin_address,
        lightning_address,
        verified,
        active
      ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, FALSE, FALSE)
      RETURNING id, business_name, contact_email`,
      [
        data.businessName,
        data.businessType,
        data.description || null,
        data.contactName,
        data.contactEmail,
        data.contactPhone,
        data.address,
        data.region,
        data.websiteUrl || null,
        data.charityRatio,
        data.bitcoinAddress || null,
        data.lightningAddress || null,
      ]
    )

    const partner = result.rows[0]

    // TODO: Send verification email to admin
    // TODO: Send welcome email to partner

    return NextResponse.json({
      success: true,
      message: 'Application submitted! We will review and contact you within 48 hours.',
      partnerId: partner.id,
    })
  } catch (error) {
    if (error instanceof z.ZodError) {
      return NextResponse.json(
        { success: false, errors: error.errors },
        { status: 400 }
      )
    }

    console.error('Partner registration error:', error)
    return NextResponse.json(
      { success: false, message: 'Registration failed' },
      { status: 500 }
    )
  }
}
