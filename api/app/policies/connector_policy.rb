class ConnectorPolicy < ApplicationPolicy
  def index? = readable?
  def show? = readable?
  # Triggering a collection writes evidence, so auditors cannot do it.
  def update? = writable?
end
