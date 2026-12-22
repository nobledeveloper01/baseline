# Default-deny. Every action is false unless a subclass says otherwise, so a
# new controller action without a matching policy method fails closed.
class ApplicationPolicy
  attr_reader :user, :record

  def initialize(user, record)
    @user = user
    @record = record
  end

  def index? = false
  def show? = false
  def create? = false
  def update? = false
  def destroy? = false

  # Readers are anyone in the tenant, including the read-only auditor role.
  def readable? = user.present?

  # Writers exclude auditors by design.
  def writable? = user.present? && !user.read_only?

  class Scope
    attr_reader :user, :scope

    def initialize(user, scope)
      @user = user
      @scope = scope
    end

    # TenantScoped already fences by tenant at the query layer, so a policy
    # scope that returned scope.all would be correct but silent about why.
    # Being explicit keeps the two layers independently reviewable.
    def resolve = scope.all
  end
end
