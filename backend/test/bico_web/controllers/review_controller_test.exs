defmodule BicoWeb.ReviewControllerTest do
  use BicoWeb.ConnCase, async: true

  alias Bico.{Accounts, Chats, Jobs, Subscriptions}

  @password "password12345678"

  defp token_for(user) do
    {:ok, jwt, _} = Bico.Guardian.encode_and_sign(user)
    jwt
  end

  defp hirer_and_worker(_ctx) do
    {:ok, hirer} =
      Accounts.register_user(%{
        "name" => "Ana Contratante",
        "email" => "ana-hirer-review@example.com",
        "password" => @password,
        "cpf" => "52998224725",
        "date_of_birth" => "1988-05-10",
        "pix_receive_key" => "hirer.pix@example.com"
      })

    {:ok, worker} =
      Accounts.register_user(%{
        "name" => "Bruno Prestador",
        "email" => "bruno-worker-review@example.com",
        "password" => @password,
        "cpf" => "39053344705",
        "date_of_birth" => "1992-11-21",
        "pix_receive_key" => "worker.pix@example.com"
      })

    {:ok, job} =
      Jobs.create_job(hirer, %{
        title: "Eletricista residencial",
        description: "Trocar disjuntor.",
        latitude: -23.561414,
        longitude: -46.656139
      })

    {:ok, conv} = Chats.open_for_job(job.id, worker)

    %{hirer: hirer, worker: worker, job: job, conversation: conv}
  end

  test "POST /api/chats/:id/reviews permite avaliar ao abrir conversa", %{conn: conn} do
    %{hirer: hirer, worker: worker, conversation: conv} = hirer_and_worker(%{})

    hirer_jwt = token_for(hirer)
    worker_id = worker.id

    resp =
      conn
      |> put_req_header("authorization", "Bearer #{hirer_jwt}")
      |> put_req_header("content-type", "application/json")
      |> post("/api/chats/#{conv.id}/reviews", %{rating: 4, comment: "Atencioso no chat."})

    assert %{
             "data" => %{
               "review" => %{
                 "rating" => 4,
                 "reviewee_id" => ^worker_id,
                 "conversation_id" => conversation_id
               }
             }
           } = json_response(resp, 201)

    assert conversation_id == conv.id

    dup =
      conn
      |> put_req_header("authorization", "Bearer #{hirer_jwt}")
      |> post("/api/chats/#{conv.id}/reviews", %{rating: 5})

    assert %{"error" => _} = json_response(dup, 422)
  end

  test "GET /api/chats inclui my_review após avaliar", %{conn: conn} do
    %{hirer: hirer, conversation: conv} = hirer_and_worker(%{})
    jwt = token_for(hirer)

    _ =
      conn
      |> put_req_header("authorization", "Bearer #{jwt}")
      |> post("/api/chats/#{conv.id}/reviews", %{rating: 3})

    list =
      conn
      |> put_req_header("authorization", "Bearer #{jwt}")
      |> get("/api/chats")

    assert %{"data" => %{"conversations" => conversations}} = json_response(list, 200)
    row = Enum.find(conversations, &(&1["id"] == conv.id))
    assert row["my_review"]["rating"] == 3
  end
end
