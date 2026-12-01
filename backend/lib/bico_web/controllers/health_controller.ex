defmodule BicoWeb.HealthController do
  use BicoWeb, :controller

  def index(conn, _params) do
    json(conn, %{data: %{status: "ok"}})
  end
end
