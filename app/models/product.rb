class Product < ApplicationRecord
  MOCK_STOCK = { "S" => 20, "M" => 30, "L" => 30, "XL" => 20 }

  has_many :variants
  has_many :orders, through: :variants

  # In the order people expect: S, M, L, XL.
  def sizes
    variants.sort_by { |variant| MOCK_STOCK.keys.index(variant.size) }
  end

  # The made-up product that the store and the demo sell.
  def self.create_mock!
    transaction do
      create!(name: "Last One", price_cents: 5000).tap do |product|
        MOCK_STOCK.each { |size, stock| product.variants.create!(size: size, stock: stock) }
      end
    end
  end
end
