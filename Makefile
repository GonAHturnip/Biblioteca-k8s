ENTORNO ?= desarrollo

NS_desarrollo := biblioteca-dev
NS_produccion := biblioteca-prod
NS := $(NS_$(ENTORNO))

ifeq ($(NS),)
$(error ENTORNO debe ser "desarrollo" o "produccion" (recibido: "$(ENTORNO)"))
endif

OVERLAY := overlays/$(ENTORNO)
TIMEOUT ?= 120s

.DEFAULT_GOAL := help
.PHONY: help ver validar deploy test estado borrar todo

help:
	@echo "Uso: make <objetivo> [ENTORNO=desarrollo|produccion]"
	@echo ""
	@echo "Objetivos:"
	@echo "  help     Muestra la ayuda (objetivo por defecto)"
	@echo "  ver      Muestra el YAML final de la variante, sin aplicarlo"
	@echo "  validar  Comprueba que las dos variantes se generan sin errores"
	@echo "  deploy   Aplica la variante y espera a que los Deployments esten listos"
	@echo "  test     Prueba web y catalogo desde un Pod temporal"
	@echo "  estado   Muestra Deployments y Services en todos los namespaces"
	@echo "  borrar   Borra la variante indicada"
	@echo "  todo     Ejecuta validar, deploy y test"
	@echo ""
	@echo "Entorno actual: $(ENTORNO) (namespace $(NS))"
	@echo "Ejemplo: make deploy ENTORNO=produccion"

ver:
	@kubectl kustomize $(OVERLAY)

validar:
	@for env in desarrollo produccion; do \
	  echo "Validando overlays/$$env ..."; \
	  kubectl kustomize overlays/$$env > /dev/null || exit 1; \
	  echo "  OK"; \
	done

deploy:
	kubectl apply -k $(OVERLAY)
	kubectl rollout status deployment/web -n $(NS) --timeout=$(TIMEOUT)
	kubectl rollout status deployment/catalogo -n $(NS) --timeout=$(TIMEOUT)

test:
	@echo "Probando $(ENTORNO) (namespace $(NS)) ..."
	@kubectl run test-biblioteca -n $(NS) --rm -i --restart=Never \
	  --image=curlimages/curl --command -- sh -c '\
	  set -e; \
	  curl -fsS --max-time 5 -o /dev/null http://web && echo "web: OK"; \
	  echo "catalogo: $$(curl -fsS --max-time 5 http://catalogo)"'

estado:
	@kubectl get deployments,services -A -l part-of=biblioteca

borrar:
	kubectl delete -k $(OVERLAY) --ignore-not-found

todo: validar deploy test
