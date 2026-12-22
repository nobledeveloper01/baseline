# Licence verification, and whether it actually stops anything.
#
# The status is always reported truthfully, in every environment, so the
# banner tells the truth while developing. Whether a restricted status also
# *blocks writes* is separate, and off outside production: a developer
# running the application locally should see what a customer would see
# without having to hold a licence key to get any work done.
#
# Deployments that want to rehearse the restriction — a staging environment
# standing in for a customer's server — set BASELINE_LICENCE_ENFORCED=true.
module Licensing
  def self.enforced?
    return true if ENV["BASELINE_LICENCE_ENFORCED"] == "true"
    return false if ENV["BASELINE_LICENCE_ENFORCED"] == "false"

    Rails.env.production?
  end
end
