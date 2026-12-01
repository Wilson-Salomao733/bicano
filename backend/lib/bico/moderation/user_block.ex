defmodule Bico.Moderation.UserBlock do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "user_blocks" do
    belongs_to :blocker, Bico.Accounts.User
    belongs_to :blocked, Bico.Accounts.User

    timestamps(type: :utc_datetime)
  end

  def changeset(block, attrs) do
    block
    |> cast(attrs, [:blocker_id, :blocked_id])
    |> validate_required([:blocker_id, :blocked_id])
    |> check_not_self()
    |> foreign_key_constraint(:blocker_id)
    |> foreign_key_constraint(:blocked_id)
    |> unique_constraint([:blocker_id, :blocked_id])
  end

  defp check_not_self(changeset) do
    blocker = get_field(changeset, :blocker_id)
    blocked = get_field(changeset, :blocked_id)

    if blocker && blocked && blocker == blocked do
      add_error(changeset, :blocked_id, "cannot_block_self")
    else
      changeset
    end
  end
end
