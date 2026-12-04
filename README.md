# kubernetes-job-sidecar-demo

[![Check](https://github.com/sproshchaev/kubernetes-job-sidecar-demo/actions/workflows/check.yml/badge.svg)](https://github.com/sproshchaev/kubernetes-job-sidecar-demo/actions/workflows/check.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

**Сергей Прощаев**

[![Website](https://img.shields.io/badge/prosoft.pages.dev-blue?logo=googlechrome&logoColor=white)](https://prosoft.pages.dev)
[![LinkedIn](https://img.shields.io/badge/LinkedIn-sproshchaev-0A66C2)](https://www.linkedin.com/in/sproshchaev/)
[![Habr](https://img.shields.io/badge/Habr-sproshchaev-65A3BE?logo=habr&logoColor=white)](https://habr.com/ru/users/sproshchaev/)

---

## 1. Что это

Три сценария диагностики Kubernetes Job. В двух основной контейнер успешно завершается, в третьем продолжает ждать. Стенд показывает, как по состояниям контейнеров, Pod и Job различить причины. Он сопровождает [статью на Хабре](https://habr.com/ru/companies/otus/articles/1114350/).

## Оглавление

- [Что внутри](#2-что-внутри)
- [Требования](#3-требования)
- [Быстрый старт](#4-быстрый-старт)
- [Использование](#5-использование)
- [Ограничения](#6-ограничения)
- [Лицензия](#7-лицензия)
- [Полезные ссылки](#8-полезные-ссылки)

## 2. Что внутри

- `jobs.yaml` — три Job с одним worker и одним helper на Pod.
- `report.jq` — строит отчет по объектам, которые вернул API.
- `inspect-job.sh` — читает Job и его Pod с проверкой UID владельца.
- `expected.txt` — эталон состояний.
- `run.sh` — создает отдельный кластер kind, проверяет результат и удаляет кластер.

## 3. Требования

- Bash 3.2 или новее, jq 1.6 или новее и запущенный Docker Engine.
- kind v0.33.0 и kubectl v1.37.0. Версия Kubernetes и дайджест образа узла заданы в скрипте.
- Доступ к Docker Hub для загрузки образов кластера и контейнеров.

## 4. Быстрый старт

В каталоге клона выполните:

```bash
./run.sh
```

Скрипт печатает таблицу после сверки с эталоном. Несовпадение дает код выхода 1. При ошибке после создания кластера скрипт пишет состояния объектов, события и логи в stderr перед очисткой. В CI они доступны в журнале запуска.

## 5. Использование

| Job | Фаза Pod | Worker | Helper | Секция helper | Политика helper | Active | Succeeded | Есть `Complete=True`? |
| --- | --- | --- | --- | --- | --- | ---: | ---: | --- |
| `native-helper` | `Succeeded` | `exit=0` | `Terminated` | `initContainers` | `Always` | 0 | 1 | true |
| `regular-helper` | `Running` | `exit=0` | `Running` | `containers` | — | 1 | 0 | false |
| `waiting-worker` | `Running` | `Running` | `Running` | `initContainers` | `Always` | 1 | 0 | false |

Последняя колонка отвечает, есть ли у Job условие `Complete` со статусом `True`. Отсутствующие счетчики выводятся как нули. В двух сценариях с кодом выхода 0 worker печатает `export-finished`, в сценарии ожидания — `waiting-for-upstream`.

`run.sh` удаляет свой кластер после прогона. Для разбора отдельно существующего Job проверьте текущий контекст kubectl и укажите namespace и имя задачи.

```bash
./inspect-job.sh default regular-helper
```

В JSON-выводе есть UID Job и каждого принадлежащего ему Pod, условия Job, политика и состояния контейнеров. Скрипт сначала отбирает Pod по стандартной метке Job, затем сверяет UID контроллера. Чтение двух ресурсов происходит отдельными запросами.

## 6. Ограничения

Стенд проверяет наблюдаемое состояние каждого Job с одним Pod. Worker печатает маркер вместо записи настоящей выгрузки. Помощник и ожидающий worker выполняют конечную команду `sleep 3600`. Состояния в таблице сняты до истечения этого интервала. Код выхода helper при остановке не входит в эталон.

## 7. Лицензия

[MIT](LICENSE)

## 8. Полезные ссылки

- [Статья на Хабре](https://habr.com/ru/companies/otus/articles/1114350/)
- [Жизненный цикл sidecar-контейнеров](https://kubernetes.io/docs/concepts/workloads/pods/sidecar-containers/)
- [Статусы и условия Job](https://kubernetes.io/docs/concepts/workloads/controllers/job/)
