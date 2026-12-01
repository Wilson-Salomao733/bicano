defmodule Bico.Repo do
  use Ecto.Repo,
    otp_app: :bico,
    adapter: Ecto.Adapters.Postgres
end
