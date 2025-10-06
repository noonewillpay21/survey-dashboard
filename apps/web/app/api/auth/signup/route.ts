import { NextRequest, NextResponse } from 'next/server'
import { hashPassword, createToken, generateReferralCode } from '@/lib/auth'

export async function POST(request: NextRequest) {
  try {
    const { email, password, username, referredByCode } = await request.json()

    // Validate input
    if (!email || !password || !username) {
      return NextResponse.json(
        { error: 'Missing required fields' },
        { status: 400 }
      )
    }

    // Check if user already exists
    // TODO: Add actual database check
    const userExists = false // Replace with DB query

    if (userExists) {
      return NextResponse.json(
        { error: 'User already exists' },
        { status: 409 }
      )
    }

    // Hash password
    const passwordHash = await hashPassword(password)

    // Generate referral code
    const referralCode = generateReferralCode(email)

    // Create user in database
    // TODO: Add actual database insert
    const user = {
      id: 'user_' + Date.now(),
      email,
      username,
      referralCode,
      referredByCode: referredByCode || null,
    }

    // If referred by someone, update referrer's count
    if (referredByCode) {
      // TODO: Update referrer's referral_count
      // await updateReferralCount(referredByCode)
    }

    // Create session token
    const token = await createToken({
      id: user.id,
      email: user.email,
      username: user.username,
      referralCode: user.referralCode,
    })

    const response = NextResponse.json({
      success: true,
      user: {
        id: user.id,
        email: user.email,
        username: user.username,
        referralCode: user.referralCode,
      }
    })

    // Set cookie
    response.cookies.set('auth-token', token, {
      httpOnly: true,
      secure: process.env.NODE_ENV === 'production',
      sameSite: 'lax',
      maxAge: 60 * 60 * 24 * 7, // 7 days
    })

    return response
  } catch (error) {
    console.error('Signup error:', error)
    return NextResponse.json(
      { error: 'Failed to create account' },
      { status: 500 }
    )
  }
}
