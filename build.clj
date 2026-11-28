(ns build
  (:require [clojure.java.io :as jio]
            [clojure.tools.build.api :as b])
  (:import [java.io File]
           [java.nio.file.attribute FileTime]
           [java.util.zip ZipEntry ZipFile ZipOutputStream]))

(def version "1.0.0")
(def class-dir "target/classes")
(def uber-file "target/mc-whitelist-1.0.0-standalone.jar")

(def ^long fixed-entry-time-millis 1704067200000)

(def basis (delay (b/create-basis {:project "deps.edn"})))

(defn clean [_]
  (b/delete {:path "target"}))

(defn- normalize-jar! [jar-file]
  (let [tmp-file (File. (str jar-file ".normalized"))
        ^ZipFile zip (ZipFile. (jio/file jar-file))
        entries (atom [])]
    (try
      (let [e (.entries zip)]
        (loop []
          (when (.hasMoreElements e)
            (let [^ZipEntry entry (.nextElement e)]
              (when-not (.isDirectory entry)
                (with-open [is (.getInputStream zip entry)]
                  (swap! entries conj {:path (.getName entry) :bytes (.readAllBytes is)}))))
            (recur))))
      (finally (.close zip)))
    (let [manifest (first (filter #(= "META-INF/MANIFEST.MF" (:path %)) @entries))
          rest-entries (remove #(= "META-INF/MANIFEST.MF" (:path %)) @entries)]
      (with-open [zos (ZipOutputStream. (jio/output-stream tmp-file))]
        (.putNextEntry zos (doto (ZipEntry. "META-INF/MANIFEST.MF")
                             (.setLastModifiedTime (FileTime/fromMillis fixed-entry-time-millis))))
        (.write zos (:bytes manifest))
        (.closeEntry zos)
        (doseq [{:keys [path bytes]} (sort-by :path rest-entries)]
          (.putNextEntry zos (doto (ZipEntry. path)
                               (.setLastModifiedTime (FileTime/fromMillis fixed-entry-time-millis))))
          (.write zos bytes)
          (.closeEntry zos)))
      (java.nio.file.Files/deleteIfExists (.toPath (jio/file uber-file)))
      (java.nio.file.Files/move (.toPath tmp-file) (.toPath (jio/file uber-file))
                               (into-array java.nio.file.StandardCopyOption
                                           [java.nio.file.StandardCopyOption/REPLACE_EXISTING])))))

(defn uber [_]
  (clean nil)
  (b/copy-dir {:src-dirs ["src"]
               :target-dir class-dir})
  (b/compile-clj {:basis @basis
                  :ns-compile '[mc-whitelist.core]
                  :class-dir class-dir})
  (b/uber {:class-dir class-dir
           :uber-file uber-file
           :basis @basis
           :main 'mc-whitelist.core})
  (normalize-jar! uber-file))
