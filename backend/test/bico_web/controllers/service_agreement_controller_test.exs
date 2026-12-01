defmodule BicoWeb.ServiceAgreementControllerTest do
  use BicoWeb.ConnCase, async: true

  alias Bico.{Accounts, Chats, Jobs, Repo}
  alias Bico.Payments.Intent

  @password "password12345678"

  defp token_for(user) do
    {:ok, jwt, _} = Bico.Guardian.encode_and_sign(user)
    jwt
  end

  defp hirer_and_worker(ctx) do
    {:ok, hirer} =
      Accounts.register_user(%{
        "name" => ctx.hirer_name,
        "email" => ctx.hirer_email,
        "password" => @password,
        "cpf" => ctx.hirer_cpf,
        "date_of_birth" => ctx.hirer_dob,
        "pix_receive_key" => ctx[:hirer_pix] || "hirer.pix+#{ctx.hirer_email}@example.com"
      })

    {:ok, worker} =
      Accounts.register_user(%{
        "name" => ctx.worker_name,
        "email" => ctx.worker_email,
        "password" => @password,
        "cpf" => ctx.worker_cpf,
        "date_of_birth" => ctx.worker_dob,
        "pix_receive_key" => ctx[:worker_pix] || "worker.pix+#{ctx.worker_email}@example.com"
      })

    {:ok, job} =
      Jobs.create_job(hirer, %{
        title: "Ajuda com mudança",
        description: "Carregar caixas até o 3o andar.",
        latitude: -23.561414,
        longitude: -46.656139
      })

    {:ok, conv} = Chats.open_for_job(job.id, worker)

    %{hirer: hirer, worker: worker, job: job, conversation: conv}
  end

  test "full happy path: aceite mútuo → confirmação webhook (equivalente) → released", %{
    conn: conn
  } do
    ctx = %{
      hirer_name: "Ana Contratante",
      hirer_email: "ana-hirer@example.com",
      hirer_cpf: "52998224725",
      hirer_dob: "1988-05-10",
      worker_name: "Bruno Prestador",
      worker_email: "bruno-worker@example.com",
      worker_cpf: "39053344705",
      worker_dob: "1992-11-21"
    }

    %{hirer: hirer, worker: worker, conversation: conv} = hirer_and_worker(ctx)

    hirer_jwt = token_for(hirer)
    worker_jwt = token_for(worker)

    create_resp =
      conn
      |> put_req_header("authorization", "Bearer #{hirer_jwt}")
      |> put_req_header("content-type", "application/json")
      |> post("/api/chats/#{conv.id}/agreements", %{
        amount: "150.00",
        service_address_text: "Av. Paulista, 1000 — apto 42",
        notes: "Serviço em até 2 dias úteis."
      })

    assert %{
             "data" => %{
               "agreement" => %{"id" => agreement_id, "status" => "pending_acceptance"} = created
             }
           } =
             json_response(create_resp, 201)

    assert Decimal.equal?(Decimal.new(to_string(created["fee_percent"])), Decimal.new("5.00"))

    early_review_resp =
      conn
      |> put_req_header("authorization", "Bearer #{hirer_jwt}")
      |> post("/api/chats/#{conv.id}/reviews", %{rating: 5})

    assert %{"data" => %{"review" => %{"rating" => 5}}} = json_response(early_review_resp, 201)

    agreement_review_before_release =
      conn
      |> put_req_header("authorization", "Bearer #{worker_jwt}")
      |> post("/api/agreements/#{agreement_id}/reviews", %{rating: 4})

    assert %{"error" => %{"code" => "agreement_not_reviewable"}} =
             json_response(agreement_review_before_release, 422)

    _ =
      conn
      |> put_req_header("authorization", "Bearer #{hirer_jwt}")
      |> post("/api/agreements/#{agreement_id}/accept", %{})

    accept_worker =
      conn
      |> put_req_header("authorization", "Bearer #{worker_jwt}")
      |> post("/api/agreements/#{agreement_id}/accept", %{})

    assert %{"data" => %{"agreement" => %{"status" => "awaiting_payment"} = ag2}} =
             json_response(accept_worker, 200)

    assert ag2["snapshot_hash"] != nil

    intent = Repo.get_by!(Intent, service_agreement_id: agreement_id)

    {:ok, _} =
      intent
      |> Intent.update_changeset(%{psp_charge_id: "pay_test_agreement_flow"})
      |> Repo.update()

    assert {:ok, _} =
             Bico.ServiceAgreements.apply_psp_charge_captured(
               "pay_test_agreement_flow",
               %{"payment_event" => %{"source" => "asaas", "status" => "RECEIVED"}}
             )

    done_resp =
      conn
      |> put_req_header("authorization", "Bearer #{hirer_jwt}")
      |> post("/api/agreements/#{agreement_id}/confirm-complete", %{})

    assert %{"data" => %{"agreement" => %{"status" => "released"}}} =
             json_response(done_resp, 200)

    worker_id = worker.id
    hirer_id = hirer.id

    review_resp =
      conn
      |> put_req_header("authorization", "Bearer #{worker_jwt}")
      |> post("/api/agreements/#{agreement_id}/reviews", %{
        rating: 5,
        comment: "Contratante confirmou corretamente."
      })

    assert %{
             "data" => %{
               "review" => %{
                 "rating" => 5,
                 "reviewer_id" => ^worker_id,
                 "reviewee_id" => ^hirer_id
               }
             }
           } = json_response(review_resp, 201)
  end

  test "accept sem CPF completo retorna identity_incomplete", %{conn: conn} do
    ctx = %{
      hirer_name: "Ana2",
      hirer_email: "ana2@example.com",
      hirer_cpf: "11144477735",
      hirer_dob: "1988-05-10",
      worker_name: "Bruno2",
      worker_email: "bruno2@example.com",
      worker_cpf: "39053344705",
      worker_dob: "1992-11-21"
    }

    %{hirer: hirer, worker: worker, conversation: conv} = hirer_and_worker(ctx)

    {:ok, _} =
      hirer
      |> Ecto.Changeset.change(%{cpf: nil, date_of_birth: nil})
      |> Repo.update()

    hirer_jwt = token_for(hirer)
    worker_jwt = token_for(worker)

    create_resp =
      conn
      |> put_req_header("authorization", "Bearer #{hirer_jwt}")
      |> put_req_header("content-type", "application/json")
      |> post("/api/chats/#{conv.id}/agreements", %{amount: "50.00"})

    assert %{"data" => %{"agreement" => %{"id" => agreement_id}}} =
             json_response(create_resp, 201)

    conn
    |> put_req_header("authorization", "Bearer #{hirer_jwt}")
    |> post("/api/agreements/#{agreement_id}/accept", %{})

    worker_resp =
      conn
      |> put_req_header("authorization", "Bearer #{worker_jwt}")
      |> post("/api/agreements/#{agreement_id}/accept", %{})

    assert %{"error" => %{"code" => "identity_incomplete"}} = json_response(worker_resp, 422)
  end

  test "accept sem chave PIX retorna pix_receive_key_missing", %{conn: conn} do
    ctx = %{
      hirer_name: "AnaPix",
      hirer_email: "ana-pix@example.com",
      hirer_cpf: "52998224725",
      hirer_dob: "1988-05-10",
      worker_name: "BrunoPix",
      worker_email: "bruno-pix@example.com",
      worker_cpf: "39053344705",
      worker_dob: "1992-11-21"
    }

    %{hirer: hirer, worker: worker, conversation: conv} = hirer_and_worker(ctx)

    {:ok, _} =
      worker
      |> Ecto.Changeset.change(%{pix_receive_key: nil})
      |> Repo.update()

    hirer_jwt = token_for(hirer)
    worker_jwt = token_for(worker)

    create_resp =
      conn
      |> put_req_header("authorization", "Bearer #{hirer_jwt}")
      |> put_req_header("content-type", "application/json")
      |> post("/api/chats/#{conv.id}/agreements", %{amount: "50.00"})

    assert %{"data" => %{"agreement" => %{"id" => agreement_id}}} =
             json_response(create_resp, 201)

    conn
    |> put_req_header("authorization", "Bearer #{hirer_jwt}")
    |> post("/api/agreements/#{agreement_id}/accept", %{})

    worker_resp =
      conn
      |> put_req_header("authorization", "Bearer #{worker_jwt}")
      |> post("/api/agreements/#{agreement_id}/accept", %{})

    assert %{"error" => %{"code" => "pix_receive_key_missing"}} = json_response(worker_resp, 422)
  end
end
