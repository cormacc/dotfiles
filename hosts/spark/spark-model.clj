;; spark-model: select the one model server that runs on the Spark. models.nix
;; prepends `models` (name -> unit), `systemctl` and `sudo`. Conflicts= on the
;; units stops the running server when another starts, so `switch` only
;; queues a start. Readiness is the client's job: it polls the API on port
;; 8000, which this script does not touch.
(require '[babashka.process :refer [shell]]
         '[cheshire.core :as json]
         '[clojure.string :as str])

(defn state [unit]
  (-> (shell {:out :string :continue true} systemctl "is-active" unit)
      :out str/trim))

(defn status []
  (let [rows (for [[name unit] models] {:name name :unit unit :state (state unit)})]
    {:models rows
     :active (some #(when (#{"active" "activating" "deactivating" "reloading"} (:state %)) (:name %)) rows)}))

(defn as-root [& args]
  (apply shell sudo "-n" systemctl args))

(defn usage []
  (println "usage: spark-model list | status | switch <name> | stop")
  (println "models:" (str/join ", " (keys models))))

(let [[cmd name] *command-line-args*]
  (case cmd
    "list" (doseq [[n u] models] (println n u))
    "status" (println (json/generate-string (status)))
    "switch" (if-let [unit (get models name)]
               (as-root "start" "--no-block" unit)
               (do (usage) (System/exit 2)))
    "stop" (apply as-root "stop" "--no-block" (vals models))
    (do (usage) (System/exit (if cmd 2 0)))))
