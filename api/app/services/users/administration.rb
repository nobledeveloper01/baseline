module Users
  # The rules that stop an administrator breaking their own tenant.
  #
  # Each of these is a real failure mode rather than a hypothetical. The common
  # one is an admin demoting or deactivating themselves and locking the
  # organisation out of its own compliance record.
  class Administration
    class Refused < StandardError; end

    def initialize(actor)
      @actor = actor
    end

    # Deactivating is reversible. It is still refused when it would leave
    # nobody able to administer the tenant.
    def deactivate!(user)
      refuse "You cannot deactivate your own account." if user.id == @actor.id
      refuse_if_last_admin(user)

      user.update!(deactivated_at: Time.current)
      record(user, "user.deactivated", { email: user.email, role: user.role })
      user
    end

    def reactivate!(user)
      user.update!(deactivated_at: nil)
      record(user, "user.reactivated", { email: user.email, role: user.role })
      user
    end

    def change_role!(user, role)
      refuse "You cannot change your own role." if user.id == @actor.id
      refuse "#{role} is not a role." unless User::ROLES.include?(role)

      was = user.role
      return user if was == role

      refuse_if_last_admin(user) if was == "admin"

      user.update!(role: role)
      record(user, "user.role_changed", { email: user.email, from: was, to: role })
      user
    end

    def invite!(attributes)
      user = User.new(attributes.merge(tenant: Current.tenant))
      user.save!
      record(user, "user.invited", { email: user.email, role: user.role })
      user
    end

    private

    def refuse(message) = raise(Refused, message)

    # Counted rather than assumed. "There must be another admin somewhere" is
    # how a tenant ends up with none.
    def refuse_if_last_admin(user)
      return unless user.admin?

      others = User.where(role: "admin", deactivated_at: nil)
                   .where.not(id: user.id).count
      return if others.positive?

      refuse "#{user.name} is the only active administrator. Promote someone " \
             "else first, or the organisation loses control of its own record."
    end

    def record(user, action, changeset)
      AuditEvent.record!(action: action, subject: user, changeset: changeset)
    end
  end
end
