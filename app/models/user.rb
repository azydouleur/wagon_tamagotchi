class User < ApplicationRecord
  has_many :challenges, dependent: :destroy
  has_many :user_answers, dependent: :destroy
  has_many :purchases, dependent: :destroy
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable
  # Only checked on sign up and when renaming the pet (save(context: :rename)),
  # so existing users without a name can still be updated elsewhere
  validates :tama_name, presence: { message: "Give a name to your pet" }, length: { maximum: 20 },
                        format: { with: /\A\w+\z/, message: "only letters, numbers and underscores" },
                        on: %i[create rename]
end
