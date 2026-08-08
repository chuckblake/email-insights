---
title: "Coupons and Promotions"
description: "Stripe coupon integration — data model, admin UI, checkout integration, webhook sync"
category: application
applies_to: [coupons, promotions, stripe, discounts, checkout, payments]
last_updated: 2026-04-01
---

# Coupons and Promotions

Guide for implementing Stripe-backed coupon and promotion code support. This covers the data model, Stripe integration, admin UI, and checkout flow.

## Stripe Concepts

Stripe has two related objects:

| Stripe Object | Purpose | Visibility |
|---------------|---------|------------|
| **Coupon** | Defines the discount (e.g., 20% off, $10 off) | Internal — not shared with customers |
| **Promotion Code** | A customer-facing code (e.g., `SAVE20`) linked to a Coupon | Shareable — what customers type at checkout |

A single Coupon can have multiple Promotion Codes. The Coupon defines the discount; the Promotion Code is the entry point for customers.

## Data Model

### Coupon Table

```ruby
create_table :coupons do |t|
  t.string :stripe_coupon_id, null: false
  t.string :stripe_promotion_code_id
  t.string :code, null: false             # Customer-facing code (e.g., "SAVE20")
  t.string :name                          # Internal name for admin reference
  t.string :discount_type, null: false    # "percent" or "fixed"
  t.integer :discount_value, null: false  # Percent (20) or cents (1000)
  t.string :currency, default: "usd"     # For fixed-amount discounts
  t.integer :max_redemptions             # nil = unlimited
  t.integer :redemption_count, default: 0
  t.datetime :expires_at
  t.boolean :active, default: true, null: false
  t.timestamps

  t.index :stripe_coupon_id, unique: true
  t.index :code, unique: true
end
```

### Coupon Model

```ruby
class Coupon < ApplicationRecord
  validates :code, presence: true, uniqueness: { case_sensitive: false }
  validates :stripe_coupon_id, presence: true, uniqueness: true
  validates :discount_type, presence: true, inclusion: { in: %w[percent fixed] }
  validates :discount_value, presence: true, numericality: { greater_than: 0 }

  scope :active, -> { where(active: true).where("expires_at IS NULL OR expires_at > ?", Time.current) }
  scope :redeemable, -> { active.where("max_redemptions IS NULL OR redemption_count < max_redemptions") }

  def percent?
    discount_type == "percent"
  end

  def fixed?
    discount_type == "fixed"
  end

  def display_discount
    if percent?
      "#{discount_value}% off"
    else
      "$#{'%.2f' % (discount_value / 100.0)} off"
    end
  end

  def redeemable?
    active? &&
      (expires_at.nil? || expires_at > Time.current) &&
      (max_redemptions.nil? || redemption_count < max_redemptions)
  end
end
```

## Services

### CouponCreator

Creates both the local Coupon record and the corresponding Stripe objects:

```ruby
class CouponCreator
  def initialize(params)
    @params = params
  end

  def call
    # 1. Create Stripe Coupon
    stripe_coupon = Stripe::Coupon.create(stripe_coupon_params)

    # 2. Create Stripe Promotion Code
    stripe_promo = Stripe::PromotionCode.create(
      coupon: stripe_coupon.id,
      code: @params[:code]
    )

    # 3. Create local record
    Coupon.create!(
      stripe_coupon_id: stripe_coupon.id,
      stripe_promotion_code_id: stripe_promo.id,
      **@params
    )
  rescue Stripe::InvalidRequestError => e
    # Handle duplicate codes, invalid params
    raise
  end

  private

  def stripe_coupon_params
    if @params[:discount_type] == "percent"
      { percent_off: @params[:discount_value], duration: "once" }
    else
      { amount_off: @params[:discount_value], currency: @params[:currency] || "usd", duration: "once" }
    end
  end
end
```

### CouponSyncer

Syncs redemption counts from Stripe back to the local database:

```ruby
class CouponSyncer
  def call
    Coupon.active.find_each do |coupon|
      stripe_coupon = Stripe::Coupon.retrieve(coupon.stripe_coupon_id)
      coupon.update!(redemption_count: stripe_coupon.times_redeemed)
    rescue Stripe::InvalidRequestError
      # Coupon deleted on Stripe side — deactivate locally
      coupon.update!(active: false)
    end
  end
end
```

Run this as a periodic job (e.g., daily) to keep counts in sync.

## Admin UI Pattern

### Index View

Display coupons in a standard admin table with:
- Code, discount display, redemption count, status (active/expired/maxed out)
- Action column: edit, deactivate

### Slideout Form

Use the standard admin slideout pattern for create/edit:
- Code (text input, uppercase enforced)
- Discount type (select: percent / fixed amount)
- Discount value (number input)
- Max redemptions (optional number input)
- Expiration date (optional date picker)

### Admin Controller

```ruby
module Admin
  class CouponsController < AdminController
    def index
      @coupons = Coupon.order(created_at: :desc).page(params[:page])
    end

    def create
      CouponCreator.new(coupon_params).call
      redirect_to admin_coupons_path, notice: "Coupon created"
    rescue Stripe::InvalidRequestError => e
      redirect_to admin_coupons_path, alert: "Stripe error: #{e.message}"
    end

    def deactivate
      coupon = Coupon.find(params[:id])
      coupon.update!(active: false)
      redirect_to admin_coupons_path, notice: "Coupon deactivated"
    end
  end
end
```

## Checkout Integration

Apply a coupon to the Stripe Checkout Session:

```ruby
class StripeCheckoutService
  def create_session(coupon: nil)
    session_params = {
      mode: "payment",
      line_items: [{ price: price_id, quantity: 1 }],
      success_url: success_url,
      cancel_url: cancel_url
    }

    # Apply promotion code if coupon provided
    if coupon&.redeemable?
      session_params[:discounts] = [{
        promotion_code: coupon.stripe_promotion_code_id
      }]
    end

    Stripe::Checkout::Session.create(session_params)
  end
end
```

### Applying Coupons from the UI

Allow users to enter a coupon code before checkout:

1. User enters code in a form field
2. Controller looks up `Coupon.redeemable.find_by(code: params[:code].upcase)`
3. If found, store `coupon_id` in the session and show the discount
4. Pass the coupon to `StripeCheckoutService` when creating the checkout session

## Webhook Updates

When `checkout.session.completed` fires, capture discount information:

```ruby
# In your webhook handler
def handle_checkout_completed(session)
  payment = Payment.find_by(stripe_session_id: session.id)
  return unless payment

  if session.total_details&.amount_discount&.positive?
    coupon = Coupon.find_by(stripe_promotion_code_id: session.discount&.promotion_code)
    payment.update!(
      coupon_id: coupon&.id,
      original_amount_cents: session.amount_total + session.total_details.amount_discount,
      discount_cents: session.total_details.amount_discount
    )
  end

  payment.activate!
end
```

## Payment Model Additions

Add coupon tracking fields to the Payment model:

```ruby
# Migration
add_reference :payments, :coupon, foreign_key: true
add_column :payments, :original_amount_cents, :integer
add_column :payments, :discount_cents, :integer, default: 0
```

```ruby
class Payment < ApplicationRecord
  belongs_to :coupon, optional: true

  def discounted?
    discount_cents.to_i > 0
  end

  def discount_display
    return nil unless discounted?
    "$#{'%.2f' % (discount_cents / 100.0)}"
  end
end
```

## Implementation Checklist

- [ ] Create `coupons` migration and model
- [ ] Create `CouponCreator` and `CouponSyncer` services
- [ ] Add admin routes and controller for coupons
- [ ] Add admin views (index, slideout form)
- [ ] Update `StripeCheckoutService` to accept coupons
- [ ] Add coupon input UI to checkout flow
- [ ] Update webhook handler to capture discount info
- [ ] Add `coupon_id`, `original_amount_cents`, `discount_cents` to payments
- [ ] Add `CouponSyncJob` as a periodic job
- [ ] Write specs for coupon model, services, and checkout flow
