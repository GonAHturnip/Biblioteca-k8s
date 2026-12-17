# Biblioteca municipal de Villanorte en Kubernetes

Despliegue de dos servicios internos (`web` y `catalogo`) con Kustomize (base + variantes) y gestionado con un Makefile. Probado en un clúster k3d (`biblioteca-lab`) sobre Fedora.

## Estructura

```
biblioteca/
├── Makefile
├── README.md
├── base/
└── overlays/
    ├── desarrollo/
    └── produccion/
```

## Diagrama

```
 Pod temporal (test)
      │
      ├──► Service web (ClusterIP :80) ───────► Deployment web (nginx, puerto http)
      │
      └──► Service catalogo (ClusterIP :80) ──► Deployment catalogo (http-echo, :5678)
```

| | Desarrollo | Producción |
|---|---|---|
| Namespace | biblioteca-dev | biblioteca-prod |
| Réplicas web / catalogo | 1 / 1 | 3 / 2 |
| Texto del catálogo | ... [DESARROLLO] | ... [PRODUCCION] |
| Memoria límite de web | la de la base | el doble |

## Uso del Makefile

La variable `ENTORNO` vale `desarrollo` por defecto. Ejemplo: `make deploy ENTORNO=produccion`.

| Objetivo | Qué hace |
|---|---|
| `make help` | Muestra la ayuda (por defecto) |
| `make ver` | Muestra el YAML final de la variante, sin aplicarlo |
| `make validar` | Comprueba que las dos variantes se generan sin errores |
| `make deploy` | Aplica la variante y espera a que los Deployments estén listos |
| `make test` | Desde un Pod temporal, prueba web y catalogo por nombre de Service |
| `make estado` | Muestra Deployments y Services en todos los namespaces |
| `make borrar` | Borra la variante indicada |
| `make todo` | Ejecuta validar, deploy y test |

## Comprobaciones

1. `make todo` y `make todo ENTORNO=produccion` dejan las dos variantes funcionando a la vez.
2. `make test` muestra el texto correcto en cada entorno.
3. `make estado` muestra las réplicas correctas en cada namespace.
4. `make ver ENTORNO=produccion` muestra el límite de memoria de web duplicado.
5. Cambiar la versión de nginx en un solo fichero llega a los dos entornos.
6. Un fichero mal escrito en `resources` hace fallar `make validar` antes de desplegar.
7. `make borrar` en los dos entornos deja el clúster sin rastro.

Salida de las pruebas:

```
Validando overlays/desarrollo ...
  OK
Validando overlays/produccion ...
  OK
kubectl apply -k overlays/desarrollo
namespace/biblioteca-dev unchanged
service/catalogo unchanged
service/web unchanged
deployment.apps/catalogo unchanged
deployment.apps/web unchanged
kubectl rollout status deployment/web -n biblioteca-dev --timeout=120s
deployment "web" successfully rolled out
kubectl rollout status deployment/catalogo -n biblioteca-dev --timeout=120s
deployment "catalogo" successfully rolled out
Probando desarrollo (namespace biblioteca-dev) ...
web: OK
catalogo: Catálogo de la Biblioteca de Villanorte [DESARROLLO]
pod "test-biblioteca" deleted from biblioteca-dev namespace
Validando overlays/desarrollo ...
  OK
Validando overlays/produccion ...
  OK
kubectl apply -k overlays/produccion
namespace/biblioteca-prod unchanged
service/catalogo unchanged
service/web unchanged
deployment.apps/catalogo unchanged
deployment.apps/web unchanged
kubectl rollout status deployment/web -n biblioteca-prod --timeout=120s
deployment "web" successfully rolled out
kubectl rollout status deployment/catalogo -n biblioteca-prod --timeout=120s
deployment "catalogo" successfully rolled out
Probando produccion (namespace biblioteca-prod) ...
web: OK
catalogo: Catálogo de la Biblioteca de Villanorte [PRODUCCION]
pod "test-biblioteca" deleted from biblioteca-prod namespace
NAMESPACE         NAME                       READY   UP-TO-DATE   AVAILABLE   AGE
biblioteca-dev    deployment.apps/catalogo   1/1     1            1           6m40s
biblioteca-dev    deployment.apps/web        1/1     1            1           6m40s
biblioteca-prod   deployment.apps/catalogo   2/2     2            2           5m29s
biblioteca-prod   deployment.apps/web        3/3     3            3           5m29s

NAMESPACE         NAME               TYPE        CLUSTER-IP     EXTERNAL-IP   PORT(S)   AGE
biblioteca-dev    service/catalogo   ClusterIP   10.43.255.48   <none>        80/TCP    6m40s
biblioteca-dev    service/web        ClusterIP   10.43.13.26    <none>        80/TCP    6m40s
biblioteca-prod   service/catalogo   ClusterIP   10.43.40.208   <none>        80/TCP    5m29s
biblioteca-prod   service/web        ClusterIP   10.43.108.43   <none>        80/TCP    5m29s
```

### Prueba 4: límite de memoria de web (desarrollo frente a producción)
```
$ make ver | grep -B3 -A3 limits
        - containerPort: 5678
          name: http
        resources:
          limits:
            cpu: 200m
            memory: 128Mi
          requests:
--
        - containerPort: 80
          name: http
        resources:
          limits:
            cpu: 200m
            memory: 128Mi
          requests:
(código de salida: 0)

$ make ver ENTORNO=produccion | grep -B3 -A3 limits
        - containerPort: 5678
          name: http
        resources:
          limits:
            cpu: 200m
            memory: 128Mi
          requests:
--
        - containerPort: 80
          name: http
        resources:
          limits:
            cpu: 200m
            memory: 256Mi
          requests:
(código de salida: 0)

```

### Prueba 5: cambiar la versión de nginx en un único fichero
```
$ make ver | grep 'image: nginx'
      - image: nginx:1.27.4
(código de salida: 0)

$ make ver ENTORNO=produccion | grep 'image: nginx'
      - image: nginx:1.27.4
(código de salida: 0)

```

### Prueba 6: un fichero mal escrito en resources hace fallar validar
```
$ make validar
Validando overlays/desarrollo ...
error: accumulating resources: accumulation err='accumulating resources from '../../base': '/home/sepe/Biblioteca-k8s/base' must resolve to a file': recursed accumulation of path '/home/sepe/Biblioteca-k8s/base': accumulating resources: accumulation err='accumulating resources from 'fichero-que-no-existe.yaml': evalsymlink failure on '/home/sepe/Biblioteca-k8s/base/fichero-que-no-existe.yaml' : lstat /home/sepe/Biblioteca-k8s/base/fichero-que-no-existe.yaml: no such file or directory': must build at directory: not a valid directory: evalsymlink failure on '/home/sepe/Biblioteca-k8s/base/fichero-que-no-existe.yaml' : lstat /home/sepe/Biblioteca-k8s/base/fichero-que-no-existe.yaml: no such file or directory
make: *** [Makefile:37: validar] Error 1
(código de salida: 2)

```

### Prueba 7: make borrar deja el clúster sin rastro
```
$ make borrar
kubectl delete -k overlays/desarrollo --ignore-not-found
(código de salida: 0)

$ make borrar ENTORNO=produccion
kubectl delete -k overlays/produccion --ignore-not-found
namespace "biblioteca-prod" deleted
(código de salida: 0)

$ kubectl get ns | grep biblioteca
(código de salida: 1)

$ kubectl get all -A -l part-of=biblioteca
No resources found
(código de salida: 0)

```

## Preguntas

**1. ¿Por qué el namespace se crea en cada variante y no en la base?**
La base no lleva namespace para poder reutilizarse en cualquier entorno. Cada variante (overlays/desarrollo y overlays/produccion) define el suyo y lo crea, con lo que biblioteca-dev y biblioteca-prod conviven en el mismo clúster aunque sus Deployments y Services se llamen igual. Además, make borrar elimina el namespace y no deja rastro.

**2. ¿Qué diferencia hay entre cambiar las réplicas con `replicas` y hacerlo con un parche?**
replicas es un campo propio de kustomization.yaml pensado solo para cambiar el número de réplicas de un Deployment por su nombre: es corto y claro. Un parche es más general, porque permite modificar cualquier campo de cualquier objeto, como hice con el texto del catálogo o el límite de memoria de web, pero es más largo y hay que indicar exactamente qué objeto y qué campo se cambia. Para las réplicas conviene replicas; para el resto, un parche.

**3. Si mañana hubiera un entorno de pruebas, ¿qué ficheros crearías y cuáles no tocarías?**
Crearía una carpeta overlays/pruebas/ con su propio kustomization.yaml: su namespace (por ejemplo biblioteca-test), la etiqueta entorno: pruebas, sus réplicas y los parches que necesite (por ejemplo el texto [PRUEBAS]). No tocaría la base ni los overlays de desarrollo y producción. Del Makefile solo añadiría el nuevo entorno: una línea NS_pruebas := biblioteca-test y pruebas en la lista del bucle de validar.
