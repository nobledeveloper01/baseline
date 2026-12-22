class AddPasswordChangedAtToUsers < ActiveRecord::Migration[8.1]
  # Changing a password should end the sessions opened with the old one.
  #
  # Tokens already carry the time they were issued, so a single timestamp per
  # user is enough to invalidate every token older than the change, without
  # storing session state anywhere. The person changing it gets a fresh token
  # in the response, so they stay signed in where they are.
  def change
    add_column :users, :password_changed_at, :datetime
  end
end
