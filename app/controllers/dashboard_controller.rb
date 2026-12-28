class DashboardController < ApplicationController
  def show
    @report = SaleReport.new
    @latest_orders = Order.includes(:variant).order(id: :desc).limit(8)
  end
end
