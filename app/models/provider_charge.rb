# The fake payment provider's own records. A real provider would keep these on
# its own computers, so the store's code must never read this table.
class ProviderCharge < ApplicationRecord
end
