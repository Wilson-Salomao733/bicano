defmodule Bico.AccountsSearchTest do
  use Bico.DataCase, async: false

  alias Bico.Accounts

  test "search_professionals filtra por palavra-chave, raio e ordena por plano + distância" do
    {:ok, viewer} =
      Accounts.register_user(%{
        "name" => "Viewer",
        "email" => "viewer-accounts-search@example.com",
        "password" => "password12345678",
        "cpf" => "52998224725",
        "date_of_birth" => "1988-05-10",
        "pix_receive_key" => "viewer@example.com"
      })

    # São Paulo centro aproximado
    origin_lat = -23.5505
    origin_lng = -46.6333

    {:ok, gold} =
      Accounts.register_user(%{
        "name" => "Ana Silva",
        "email" => "ana-gold@example.com",
        "password" => "password12345678",
        "cpf" => "39053344705",
        "date_of_birth" => "1990-01-01",
        "pix_receive_key" => "ana@example.com"
      })

    {:ok, gold} =
      Accounts.update_profile(gold, %{
        "search_keywords" => ["jardineiro", "paisagismo"],
        "home_latitude" => origin_lat + 0.05,
        "home_longitude" => origin_lng,
        "home_address_text" => "Casa Ana"
      })

    gold
    |> Ecto.Changeset.change(%{
      subscription_tier: "bicao",
      subscription_active_until:
        DateTime.add(DateTime.utc_now(), 30, :day) |> DateTime.truncate(:second)
    })
    |> Bico.Repo.update!()

    {:ok, bronze} =
      Accounts.register_user(%{
        "name" => "Bruno Costa",
        "email" => "bruno-bronze@example.com",
        "password" => "password12345678",
        "cpf" => "15350946056",
        "date_of_birth" => "1991-02-02",
        "pix_receive_key" => "bruno@example.com"
      })

    {:ok, bronze} =
      Accounts.update_profile(bronze, %{
        "search_keywords" => ["jardineiro"],
        "home_latitude" => origin_lat + 0.01,
        "home_longitude" => origin_lng,
        "home_address_text" => "Casa Bruno"
      })

    bronze
    |> Ecto.Changeset.change(%{
      subscription_tier: "biquinho",
      subscription_active_until:
        DateTime.add(DateTime.utc_now(), 30, :day) |> DateTime.truncate(:second)
    })
    |> Bico.Repo.update!()

    {:ok, far} =
      Accounts.register_user(%{
        "name" => "Longe Jardineiro",
        "email" => "longe@example.com",
        "password" => "password12345678",
        "cpf" => "11144477735",
        "date_of_birth" => "1992-03-03",
        "pix_receive_key" => "longe@example.com"
      })

    {:ok, _} =
      Accounts.update_profile(far, %{
        "search_keywords" => ["jardineiro"],
        # ~100 km ao sul
        "home_latitude" => origin_lat - 1.0,
        "home_longitude" => origin_lng,
        "home_address_text" => "Casa longe"
      })

    %{users: users, pagination: pagination} =
      Accounts.search_professionals(viewer.id, "jardineiro",
        per_page: 5,
        max_pages: 2,
        page: 1,
        lat: origin_lat,
        lng: origin_lng
      )

    assert length(users) == 2
    assert Enum.map(users, & &1.name) == ["Ana Silva", "Bruno Costa"]
    assert hd(users).tier == "bicao"
    assert Enum.at(users, 1).tier == "biquinho"
    assert is_number(hd(users).distance_km)
    assert pagination.per_page == 5

    assert {:error, :location_required} =
             Accounts.search_professionals(viewer.id, "jardineiro", per_page: 5, max_pages: 2)
  end

  test "search_professionals não encontra por nome — só por palavra-chave" do
    {:ok, viewer} =
      Accounts.register_user(%{
        "name" => "Viewer2",
        "email" => "viewer2-accounts-search@example.com",
        "password" => "password12345678",
        "cpf" => "88641577947",
        "date_of_birth" => "1988-05-10",
        "pix_receive_key" => "viewer2@example.com"
      })

    origin_lat = -23.5505
    origin_lng = -46.6333

    {:ok, carlos} =
      Accounts.register_user(%{
        "name" => "Carlos Eletricista",
        "email" => "carlos-pro@example.com",
        "password" => "password12345678",
        "cpf" => "71428793860",
        "date_of_birth" => "1990-01-01",
        "pix_receive_key" => "carlos@example.com"
      })

    {:ok, _} =
      Accounts.update_profile(carlos, %{
        "search_keywords" => ["eletricista"],
        "home_latitude" => origin_lat,
        "home_longitude" => origin_lng,
        "home_address_text" => "Casa Carlos"
      })

    %{users: by_name} =
      Accounts.search_professionals(viewer.id, "Carlos",
        per_page: 5,
        max_pages: 2,
        page: 1,
        lat: origin_lat,
        lng: origin_lng
      )

    assert by_name == []

    %{users: by_keyword} =
      Accounts.search_professionals(viewer.id, "eletricista",
        per_page: 5,
        max_pages: 2,
        page: 1,
        lat: origin_lat,
        lng: origin_lng
      )

    assert length(by_keyword) == 1
    assert hd(by_keyword).name == "Carlos Eletricista"
  end
end
