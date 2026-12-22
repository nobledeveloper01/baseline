class EvidencePolicy < ApplicationPolicy
  def index? = readable?
  def show? = readable?
  def create? = writable?
  def update? = writable?

  # Only an admin may remove evidence, and the audit event survives it.
  def destroy? = user.present? && user.admin?
end
