class ApplicationJob < ActiveJob::Base
  # Skip a job if its order no longer exists. The demo deletes all orders.
  discard_on ActiveJob::DeserializationError
end
