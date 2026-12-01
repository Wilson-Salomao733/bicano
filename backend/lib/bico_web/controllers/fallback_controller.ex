defmodule BicoWeb.FallbackController do
  @moduledoc false

  use BicoWeb, :controller

  def call(conn, {:error, %Ecto.Changeset{} = changeset}) do
    message =
      cond do
        email_already_in_use?(changeset) ->
          "Esse e-mail já está em uso"

        cpf_already_in_use?(changeset) ->
          "Este CPF já está cadastrado"

        true ->
          "validation_failed"
      end

    conn
    |> put_status(:unprocessable_entity)
    |> json(%{
      error: %{
        message: message,
        details: errors_on_changeset(changeset)
      }
    })
  end

  def call(conn, {:error, :not_found}) do
    conn
    |> put_status(:not_found)
    |> json(%{error: %{message: "not_found"}})
  end

  def call(conn, {:error, :forbidden}) do
    conn
    |> put_status(:forbidden)
    |> json(%{error: %{message: "forbidden"}})
  end

  def call(conn, {:error, :blocked}) do
    conn
    |> put_status(:forbidden)
    |> json(%{
      error: %{
        code: "blocked",
        message: "Não é possível interagir: há um bloqueio entre você e este usuário."
      }
    })
  end

  def call(conn, {:error, :subscription_people_search_forbidden}) do
    conn
    |> put_status(:forbidden)
    |> json(%{
      error: %{
        code: "subscription_people_search_forbidden",
        message:
          "A busca de profissionais está disponível no plano Bicão (Ouro). Faça upgrade para encontrar pessoas."
      }
    })
  end

  def call(conn, {:error, :subscription_bico_search_forbidden}) do
    conn
    |> put_status(:forbidden)
    |> json(%{
      error: %{
        code: "subscription_bico_search_forbidden",
        message:
          "A busca de bicos por nome está disponível a partir do plano Bicudo (Prata). Faça upgrade para usar."
      }
    })
  end

  def call(conn, {:error, :subscription_chat_limit_reached}) do
    conn
    |> put_status(:forbidden)
    |> json(%{
      error: %{
        code: "subscription_chat_limit_reached",
        message:
          "Você atingiu o limite diário de bicos novos no seu plano. Faça upgrade ou tente amanhã."
      }
    })
  end

  def call(conn, {:error, :plus_chat_limit_reached}) do
    call(conn, {:error, :subscription_chat_limit_reached})
  end

  def call(conn, {:error, :bico_applications_closed}) do
    conn
    |> put_status(:forbidden)
    |> json(%{
      error: %{
        code: "bico_applications_closed",
        message: "Este bico não está mais aceitando novos candidatos."
      }
    })
  end

  def call(conn, {:error, :pin_reservation_limit_reached}) do
    conn
    |> put_status(:forbidden)
    |> json(%{
      error: %{
        code: "pin_reservation_limit_reached",
        message: "Você já reservou um pin este mês. Só é permitido uma reserva por mês."
      }
    })
  end

  def call(conn, {:error, :subscription_feature_forbidden}) do
    conn
    |> put_status(:forbidden)
    |> json(%{
      error: %{
        code: "subscription_feature_forbidden",
        message: "Destacar bicos no mapa está disponível no plano Bicão (Ouro)."
      }
    })
  end

  def call(conn, {:error, :featured_bico_limit_reached}) do
    conn
    |> put_status(:forbidden)
    |> json(%{
      error: %{
        code: "featured_bico_limit_reached",
        message: "Você já destacou um bico este mês. Só é permitido um destaque por mês."
      }
    })
  end

  def call(conn, {:error, :hirer_cpf_required}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{
      error: %{
        code: "cpf_required_for_plus",
        message: "Complete seu CPF no perfil antes de assinar um plano pago."
      }
    })
  end

  def call(conn, {:error, :identity_incomplete}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{
      error: %{
        message: "Informe CPF válido + data de nascimento antes de aceitar o acordo.",
        code: "identity_incomplete"
      }
    })
  end

  def call(conn, {:error, :service_contracts_disabled}) do
    conn
    |> put_status(:forbidden)
    |> json(%{
      error: %{
        code: "service_contracts_disabled",
        message: "Contratos formais estão temporariamente indisponíveis."
      }
    })
  end

  def call(conn, {:error, :pix_receive_key_missing}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{
      error: %{
        message:
          "Cadastre uma chave PIX para receber (mínimo 5 caracteres) no perfil antes de aceitar acordos com pagamento.",
        code: "pix_receive_key_missing"
      }
    })
  end

  def call(conn, {:error, :payout_amount_non_positive}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{
      error: %{
        code: "payout_amount_non_positive",
        message:
          "O valor líquido após taxas do PSP não cobre o repasse. Ajuste o percentual da plataforma (BICO_DEFAULT_AGREEMENT_FEE_PERCENT) ou o valor do acordo."
      }
    })
  end

  def call(conn, {:error, :provider_cpf_required_for_payout}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{
      error: %{
        code: "provider_cpf_required_for_payout",
        message: "O prestador precisa ter CPF válido no perfil para concluir o repasse PIX."
      }
    })
  end

  def call(conn, {:error, :psp_charge_id_missing}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{
      error: %{
        code: "psp_charge_id_missing",
        message: "Cobrança PSP ausente; sincronize o pagamento antes de liberar."
      }
    })
  end

  def call(conn, {:error, :provider_missing}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{error: %{code: "provider_missing", message: "Prestador não encontrado no acordo."}})
  end

  def call(conn, {:error, :invalid_state}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{error: %{message: "invalid_state"}})
  end

  def call(conn, {:error, :agreement_not_reviewable}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{
      error: %{
        code: "agreement_not_reviewable",
        message:
          "A avaliação por contrato só é liberada depois que o serviço é confirmado e o contrato é finalizado. Você já pode avaliar pela conversa."
      }
    })
  end

  def call(conn, {:error, :bico_closure_blocked_active_agreement}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{
      error: %{
        message:
          "Não é possível encerrar este anúncio enquanto houver um contrato em pagamento ou em execução. Conclua liberações ou disputas pelo chat primeiro.",
        code: "bico_closure_blocked_active_agreement"
      }
    })
  end

  def call(conn, {:error, {:guardian_sign_failed, reason}}) do
    conn
    |> put_status(:internal_server_error)
    |> json(%{
      error: %{
        code: "guardian_sign_failed",
        message:
          "Não foi possível emitir o token de sessão após o cadastro. Verifique a configuração do Guardian (secret em dev/prod).",
        details: inspect(reason)
      }
    })
  end

  def call(conn, {:error, :verification_email_failed}) do
    conn
    |> put_status(:bad_gateway)
    |> json(%{
      error: %{
        message:
          "Cadastro não concluído: não conseguimos enviar o e-mail de confirmação. Ajuste o SMTP (SMTP_HOST/USUARIO/SENHA) ou use envio só em dev (inbox local / BICO_SKIP_EMAIL_VERIFICATION).",
        code: "verification_email_failed"
      }
    })
  end

  def call(conn, {:error, :conversation_has_active_agreement}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{
      error: %{
        message:
          "Já existe um contrato ativo nesta conversa. Cancele o contrato atual (antes do pagamento) ou conclua o fluxo antes de enviar outra proposta.",
        code: "conversation_has_active_agreement"
      }
    })
  end

  def call(conn, {:error, :already_accepted}) do
    conn
    |> put_status(:conflict)
    |> json(%{error: %{message: "already_accepted"}})
  end

  def call(conn, {:error, :payment_intent_missing}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{error: %{message: "payment_intent_missing"}})
  end

  def call(conn, {:error, {:asaas_http, status, message}})
      when is_integer(status) and status >= 400 and status < 500 do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{
      error: %{
        code: "asaas_client_error",
        message: asaas_client_help(status, message)
      }
    })
  end

  def call(conn, {:error, {:asaas_http, status, message}})
      when is_integer(status) and status >= 500 do
    conn
    |> put_status(:bad_gateway)
    |> json(%{
      error: %{
        code: "asaas_server_error",
        message:
          "Erro no servidor do Asaas (#{status}). Tente de novo em instantes. Detalhe: #{message}."
      }
    })
  end

  def call(conn, {:error, {:asaas_req, _}}) do
    conn
    |> put_status(:bad_gateway)
    |> json(%{
      error: %{
        code: "asaas_network_error",
        message:
          "Não foi possível contatar o Asaas (rede/timeout). Verifique conectividade e tente de novo."
      }
    })
  end

  def call(conn, {:error, :asaas_api_key_missing}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{
      error: %{
        code: "asaas_api_key_missing",
        message: "Configure ASAAS_API_KEY no servidor."
      }
    })
  end

  def call(conn, {:error, :apple_not_configured}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{
      error: %{
        code: "apple_not_configured",
        message: "Configure APPLE_ISSUER_ID, APPLE_KEY_ID e APPLE_PRIVATE_KEY no servidor."
      }
    })
  end

  def call(conn, {:error, :apple_invalid_transaction}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{
      error: %{
        code: "apple_invalid_transaction",
        message: "Transação Apple inválida ou não encontrada."
      }
    })
  end

  def call(conn, {:error, :apple_unknown_product}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{
      error: %{
        code: "apple_unknown_product",
        message: "Product ID da App Store não reconhecido."
      }
    })
  end

  def call(conn, {:error, :apple_bundle_mismatch}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{
      error: %{
        code: "apple_bundle_mismatch",
        message: "A transação não pertence a este app."
      }
    })
  end

  def call(conn, {:error, {:apple_http, status, message}}) do
    conn
    |> put_status(:bad_gateway)
    |> json(%{
      error: %{
        code: "apple_http_error",
        message: "App Store API retornou #{status}: #{message}"
      }
    })
  end

  def call(conn, {:error, {:apple_req, _reason}}) do
    conn
    |> put_status(:bad_gateway)
    |> json(%{
      error: %{
        code: "apple_network_error",
        message: "Não foi possível contatar a App Store. Tente novamente."
      }
    })
  end

  def call(conn, {:error, unexpected}) do
    conn
    |> put_status(:internal_server_error)
    |> json(%{error: %{message: inspect(unexpected)}})
  end

  defp errors_on_changeset(changeset) do
    Ecto.Changeset.traverse_errors(changeset, &translate_changeset_error/1)
  end

  defp translate_changeset_error({msg, opts}) do
    Enum.reduce(opts || [], msg, fn {key, val}, acc ->
      String.replace(acc, "%{" <> Atom.to_string(key) <> "}", format_error_opt(val))
    end)
  end

  defp format_error_opt(val) when is_list(val) do
    val |> Enum.map(&format_error_opt/1) |> Enum.join(", ")
  end

  defp format_error_opt(val) when is_atom(val), do: Atom.to_string(val)
  defp format_error_opt(val), do: to_string(val)

  defp email_already_in_use?(%Ecto.Changeset{errors: errors}) do
    Enum.any?(errors, fn
      {:email, {_msg, opts}} ->
        opts[:constraint] == :unique or opts[:validation] == :unsafe_unique

      _ ->
        false
    end)
  end

  defp cpf_already_in_use?(%Ecto.Changeset{errors: errors}) do
    Enum.any?(errors, fn
      {:cpf, {_msg, opts}} ->
        opts[:constraint] == :unique or opts[:validation] == :unsafe_unique

      _ ->
        false
    end)
  end

  defp asaas_client_help(status, message) when is_binary(message) do
    msg_l = String.downcase(message)

    hint =
      cond do
        status == 401 ->
          " ASAAS_API_KEY inválida/ausente ou ambiente errado (sandbox vs produção). " <>
            "Verifique também se o ASAAS_ENV bate com o prefixo da chave ($aact_hmlg_ = sandbox)."

        status in [400, 403] and
            (String.contains?(msg_l, "pix") and String.contains?(msg_l, "chave")) ->
          " A conta Asaas precisa ter ao menos uma chave PIX cadastrada (Painel → Recebimentos → Chaves Pix) para gerar cobranças PIX."

        status in [400, 403] ->
          ""

        true ->
          ""
      end

    "O Asaas recusou o pedido (#{status}).#{hint} Detalhe: #{message}"
  end

  defp asaas_client_help(status, message),
    do: "O Asaas recusou o pedido (#{status}). Detalhe: #{inspect(message)}"
end
