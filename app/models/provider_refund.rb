# The fake payment provider's own record of refunds. Like ProviderCharge, the
# store's code must never read this table.
class ProviderRefund < ApplicationRecord
end
