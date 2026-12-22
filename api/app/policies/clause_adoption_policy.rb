class ClauseAdoptionPolicy < ApplicationPolicy
  def index? = readable?
  def show? = readable?
  def update? = writable?
end
