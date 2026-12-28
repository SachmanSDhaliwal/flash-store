desc "Run the flash sale demo (deletes all orders first)"
task demo: :environment do
  FlashSaleDemo.new.run
end
