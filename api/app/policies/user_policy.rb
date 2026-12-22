# Only an admin administers people.
#
# A contributor can change control statuses and attach evidence; neither of
# those should imply the ability to grant somebody else access, or to promote
# themselves. Those are different kinds of power and are kept apart.
class UserPolicy < ApplicationPolicy
  def index? = user.admin?
  def create? = user.admin?
  def update? = user.admin?
  def destroy? = user.admin?

  class Scope < ApplicationPolicy::Scope
    def resolve
      user.admin? ? scope.all : scope.where(id: user.id)
    end
  end
end
