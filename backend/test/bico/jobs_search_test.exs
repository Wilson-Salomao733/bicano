defmodule Bico.JobsSearchTest do
  use Bico.DataCase, async: true

  alias Bico.{Accounts, Jobs}

  test "search_by_title_by_proximity ordena do mais perto ao mais longe" do
    {:ok, owner} =
      Accounts.register_user(%{
        "name" => "Owner",
        "email" => "owner-jobs-search@example.com",
        "password" => "password12345678",
        "cpf" => "52998224725",
        "date_of_birth" => "1988-05-10",
        "pix_receive_key" => "owner@example.com"
      })

    {:ok, _} =
      Jobs.create_job(owner, %{
        title: "Pintor distante",
        description: "RJ",
        latitude: -22.9068,
        longitude: -43.1729
      })

    {:ok, _} =
      Jobs.create_job(owner, %{
        title: "Pintor vizinho",
        description: "SP",
        latitude: -23.5615,
        longitude: -46.6562
      })

    %{results: results} =
      Jobs.search_by_title_by_proximity(-23.561414, -46.655881, "pintor",
        per_page: 5,
        max_pages: 2,
        page: 1
      )

    titles = Enum.map(results, fn %{bico: b} -> b.title end)
    assert hd(titles) == "Pintor vizinho"
    assert Enum.all?(results, fn %{distance_km: d} -> is_number(d) end)
  end

  test "search_by_title_nearby respeita raio do plano" do
    {:ok, owner} =
      Accounts.register_user(%{
        "name" => "Owner2",
        "email" => "owner2-jobs-search@example.com",
        "password" => "password12345678",
        "cpf" => "39053344705",
        "date_of_birth" => "1990-01-01",
        "pix_receive_key" => "owner2@example.com"
      })

    {:ok, _} =
      Jobs.create_job(owner, %{
        title: "Frete perto",
        description: "SP",
        latitude: -23.5615,
        longitude: -46.6562
      })

    {:ok, _} =
      Jobs.create_job(owner, %{
        title: "Frete longe",
        description: "RJ",
        latitude: -22.9068,
        longitude: -43.1729
      })

    %{results: results} =
      Jobs.search_by_title_nearby(-23.561414, -46.655881, 5.0, "frete",
        per_page: 10,
        max_pages: 1,
        page: 1
      )

    assert length(results) == 1
    assert hd(results).bico.title == "Frete perto"
  end
end
