class ControlAdoptionPolicy < ApplicationPolicy
  def index? = readable?
  def show? = readable?
  def create? = writable?
  def update? = writable?
  def destroy? = false
end
