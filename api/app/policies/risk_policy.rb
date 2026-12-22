class RiskPolicy < ApplicationPolicy
  def index? = readable?
  def show? = readable?
  def create? = writable?
  def update? = writable?

  # Risks are never deleted, only closed. A deleted risk is an unanswerable
  # question at audit time: nobody can show what was decided or by whom.
  def destroy? = false
end
