;; Fleet Vehicle Maintenance Scheduler Smart Contract
;; A blockchain-based smart contract for automated fleet vehicle maintenance tracking and scheduling
;; Manages vehicle registration, mileage tracking, maintenance record keeping, and automated scheduling based on configurable thresholds

;; Error codes for contract operations
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-VEHICLE-DOES-NOT-EXIST (err u101))
(define-constant ERR-INVALID-VEHICLE-PARAMETERS (err u102))
(define-constant ERR-MAINTENANCE-RECORD-NOT-FOUND (err u103))
(define-constant ERR-INVALID-MAINTENANCE-PARAMETERS (err u104))
(define-constant ERR-DUPLICATE-ENTRY-EXISTS (err u105))
(define-constant ERR-INVALID-THRESHOLD-VALUE (err u106))
(define-constant ERR-MAINTENANCE-ALREADY-COMPLETE (err u107))
(define-constant ERR-INVALID-DATE-VALUE (err u108))
(define-constant ERR-VEHICLE-CURRENTLY-IN-SERVICE (err u109))
(define-constant ERR-INVALID-STATUS-VALUE (err u110))
(define-constant ERR-INVALID-IDENTIFIER (err u111))
(define-constant ERR-INVALID-MILEAGE-VALUE (err u112))

;; Contract administrator principal
(define-constant contract-administrator tx-sender)

;; Validation bounds for contract inputs
(define-constant maximum-vehicle-identifier u1000000)
(define-constant maximum-maintenance-identifier u1000000)
(define-constant maximum-mileage-reading u10000000)
(define-constant minimum-vehicle-year u1900)
(define-constant maximum-vehicle-year u2030)
(define-constant maximum-maintenance-cost u1000000)
(define-constant maximum-interval-mileage u200000)
(define-constant maximum-interval-days u7300)
(define-constant maximum-priority-level u5)

;; Storage map for vehicle fleet information
(define-map fleet-vehicles
  { vehicle-identifier: uint }
  {
    vehicle-owner: principal,
    manufacturer-name: (string-ascii 50),
    vehicle-model: (string-ascii 50),
    production-year: uint,
    odometer-reading: uint,
    previous-service-date: uint,
    previous-service-mileage: uint,
    service-mileage-interval: uint,
    service-day-interval: uint,
    operational-status: (string-ascii 20),
    registration-block: uint
  }
)

;; Storage map for maintenance service records
(define-map service-history
  { maintenance-identifier: uint }
  {
    associated-vehicle-id: uint,
    service-category: (string-ascii 50),
    appointment-date: uint,
    completion-date: (optional uint),
    service-mileage: uint,
    service-cost: uint,
    technician-notes: (string-ascii 500),
    record-status: (string-ascii 20),
    record-creation-block: uint
  }
)

;; Storage map for maintenance type configurations
(define-map service-type-thresholds
  { service-category: (string-ascii 50) }
  {
    standard-mileage-interval: uint,
    standard-day-interval: uint,
    urgency-level: uint
  }
)

;; Auto-incrementing identifier for next vehicle registration
(define-data-var next-available-vehicle-id uint u1)

;; Auto-incrementing identifier for next maintenance record
(define-data-var next-available-maintenance-id uint u1)

;; Validates that vehicle identifier is within acceptable range
(define-private (validate-vehicle-identifier (identifier uint))
  (and (> identifier u0) (<= identifier maximum-vehicle-identifier))
)

;; Validates that maintenance identifier is within acceptable range
(define-private (validate-maintenance-identifier (identifier uint))
  (and (> identifier u0) (<= identifier maximum-maintenance-identifier))
)

;; Validates that mileage reading is within acceptable range
(define-private (validate-mileage-reading (mileage uint))
  (<= mileage maximum-mileage-reading)
)

;; Validates that vehicle year is within acceptable range
(define-private (validate-production-year (year uint))
  (and (>= year minimum-vehicle-year) (<= year maximum-vehicle-year))
)

;; Validates that vehicle status is one of the allowed values
(define-private (validate-operational-status (status (string-ascii 20)))
  (or (is-eq status "active") 
      (is-eq status "maintenance") 
      (is-eq status "inactive"))
)

;; Initializes default maintenance thresholds for common service types
(define-private (setup-default-service-thresholds)
  (begin
    (map-set service-type-thresholds
      { service-category: "oil-change" }
      { standard-mileage-interval: u5000, standard-day-interval: u90, urgency-level: u1 }
    )
    (map-set service-type-thresholds
      { service-category: "tire-rotation" }
      { standard-mileage-interval: u7500, standard-day-interval: u180, urgency-level: u2 }
    )
    (map-set service-type-thresholds
      { service-category: "brake-inspection" }
      { standard-mileage-interval: u12000, standard-day-interval: u365, urgency-level: u1 }
    )
    (map-set service-type-thresholds
      { service-category: "transmission-service" }
      { standard-mileage-interval: u30000, standard-day-interval: u730, urgency-level: u2 }
    )
    (ok true)
  )
)

;; Registers a new vehicle in the fleet management system
(define-public (add-vehicle-to-fleet 
  (manufacturer (string-ascii 50))
  (model (string-ascii 50))
  (year uint)
  (initial-mileage uint)
  (mileage-interval uint)
  (time-interval uint))
  (let ((new-vehicle-id (var-get next-available-vehicle-id)))
    (asserts! (> (len manufacturer) u0) ERR-INVALID-VEHICLE-PARAMETERS)
    (asserts! (> (len model) u0) ERR-INVALID-VEHICLE-PARAMETERS)
    (asserts! (validate-production-year year) ERR-INVALID-VEHICLE-PARAMETERS)
    (asserts! (validate-mileage-reading initial-mileage) ERR-INVALID-MILEAGE-VALUE)
    (asserts! (> mileage-interval u0) ERR-INVALID-THRESHOLD-VALUE)
    (asserts! (> time-interval u0) ERR-INVALID-THRESHOLD-VALUE)
    (asserts! (<= mileage-interval u100000) ERR-INVALID-THRESHOLD-VALUE)
    (asserts! (<= time-interval u3650) ERR-INVALID-THRESHOLD-VALUE)
    
    (map-set fleet-vehicles
      { vehicle-identifier: new-vehicle-id }
      {
        vehicle-owner: tx-sender,
        manufacturer-name: manufacturer,
        vehicle-model: model,
        production-year: year,
        odometer-reading: initial-mileage,
        previous-service-date: u0,
        previous-service-mileage: u0,
        service-mileage-interval: mileage-interval,
        service-day-interval: time-interval,
        operational-status: "active",
        registration-block: block-height
      }
    )
    
    (var-set next-available-vehicle-id (+ new-vehicle-id u1))
    (ok new-vehicle-id)
  )
)

;; Updates the current mileage reading for a vehicle and checks if maintenance is needed
(define-public (record-vehicle-mileage (vehicle-id uint) (updated-mileage uint))
  (begin
    (asserts! (validate-vehicle-identifier vehicle-id) ERR-INVALID-IDENTIFIER)
    (asserts! (validate-mileage-reading updated-mileage) ERR-INVALID-MILEAGE-VALUE)
    
    (let ((vehicle-data (unwrap! (map-get? fleet-vehicles { vehicle-identifier: vehicle-id }) ERR-VEHICLE-DOES-NOT-EXIST)))
      (asserts! (is-eq (get vehicle-owner vehicle-data) tx-sender) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (>= updated-mileage (get odometer-reading vehicle-data)) ERR-INVALID-VEHICLE-PARAMETERS)
      
      (map-set fleet-vehicles
        { vehicle-identifier: vehicle-id }
        (merge vehicle-data { odometer-reading: updated-mileage })
      )
      
      (try! (evaluate-and-schedule-service vehicle-id))
      (ok true)
    )
  )
)

;; Updates the operational status of a vehicle in the fleet
(define-public (modify-vehicle-status (vehicle-id uint) (updated-status (string-ascii 20)))
  (begin
    (asserts! (validate-vehicle-identifier vehicle-id) ERR-INVALID-IDENTIFIER)
    (asserts! (validate-operational-status updated-status) ERR-INVALID-STATUS-VALUE)
    
    (let ((vehicle-data (unwrap! (map-get? fleet-vehicles { vehicle-identifier: vehicle-id }) ERR-VEHICLE-DOES-NOT-EXIST)))
      (asserts! (or (is-eq tx-sender (get vehicle-owner vehicle-data)) (is-eq tx-sender contract-administrator)) ERR-UNAUTHORIZED-ACCESS)
      
      (map-set fleet-vehicles
        { vehicle-identifier: vehicle-id }
        (merge vehicle-data { operational-status: updated-status })
      )
      (ok true)
    )
  )
)

;; Evaluates vehicle service requirements based on mileage and time intervals
(define-private (evaluate-and-schedule-service (vehicle-id uint))
  (begin
    (let ((vehicle-data (unwrap! (map-get? fleet-vehicles { vehicle-identifier: vehicle-id }) ERR-VEHICLE-DOES-NOT-EXIST)))
      (let (
        (distance-since-service (- (get odometer-reading vehicle-data) (get previous-service-mileage vehicle-data)))
        (blocks-since-service (- block-height (get previous-service-date vehicle-data)))
      )
        (if (or 
              (>= distance-since-service (get service-mileage-interval vehicle-data))
              (>= blocks-since-service (get service-day-interval vehicle-data)))
          (match (create-service-appointment vehicle-id "routine-maintenance" (+ block-height u10))
            appointment-success (ok true)
            appointment-error (ok true)
          )
          (ok true)
        )
      )
    )
  )
)

;; Creates a scheduled maintenance appointment for a vehicle
(define-public (create-service-appointment 
  (vehicle-id uint)
  (service-type (string-ascii 50))
  (appointment-block uint))
  (begin
    (asserts! (validate-vehicle-identifier vehicle-id) ERR-INVALID-IDENTIFIER)
    (asserts! (> (len service-type) u0) ERR-INVALID-MAINTENANCE-PARAMETERS)
    (asserts! (<= (len service-type) u50) ERR-INVALID-MAINTENANCE-PARAMETERS)
    (asserts! (> appointment-block block-height) ERR-INVALID-DATE-VALUE)
    
    (let (
      (vehicle-data (unwrap! (map-get? fleet-vehicles { vehicle-identifier: vehicle-id }) ERR-VEHICLE-DOES-NOT-EXIST))
      (new-maintenance-id (var-get next-available-maintenance-id))
    )
      (asserts! (or (is-eq tx-sender (get vehicle-owner vehicle-data)) (is-eq tx-sender contract-administrator)) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (not (is-eq (get operational-status vehicle-data) "maintenance")) ERR-VEHICLE-CURRENTLY-IN-SERVICE)
      
      (map-set service-history
        { maintenance-identifier: new-maintenance-id }
        {
          associated-vehicle-id: vehicle-id,
          service-category: service-type,
          appointment-date: appointment-block,
          completion-date: none,
          service-mileage: (get odometer-reading vehicle-data),
          service-cost: u0,
          technician-notes: "",
          record-status: "scheduled",
          record-creation-block: block-height
        }
      )
      
      (var-set next-available-maintenance-id (+ new-maintenance-id u1))
      (ok new-maintenance-id)
    )
  )
)

;; Marks a scheduled maintenance appointment as completed with cost and notes
(define-public (finalize-service-record 
  (maintenance-id uint)
  (total-cost uint)
  (service-notes (string-ascii 500)))
  (begin
    (asserts! (validate-maintenance-identifier maintenance-id) ERR-INVALID-IDENTIFIER)
    (asserts! (<= total-cost maximum-maintenance-cost) ERR-INVALID-MAINTENANCE-PARAMETERS)
    (asserts! (<= (len service-notes) u500) ERR-INVALID-MAINTENANCE-PARAMETERS)
    
    (let (
      (maintenance-data (unwrap! (map-get? service-history { maintenance-identifier: maintenance-id }) ERR-MAINTENANCE-RECORD-NOT-FOUND))
      (vehicle-data (unwrap! (map-get? fleet-vehicles { vehicle-identifier: (get associated-vehicle-id maintenance-data) }) ERR-VEHICLE-DOES-NOT-EXIST))
    )
      (asserts! (or (is-eq tx-sender (get vehicle-owner vehicle-data)) (is-eq tx-sender contract-administrator)) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (is-eq (get record-status maintenance-data) "scheduled") ERR-MAINTENANCE-ALREADY-COMPLETE)
      
      (map-set service-history
        { maintenance-identifier: maintenance-id }
        (merge maintenance-data {
          completion-date: (some block-height),
          service-cost: total-cost,
          technician-notes: service-notes,
          record-status: "completed"
        })
      )
      
      (map-set fleet-vehicles
        { vehicle-identifier: (get associated-vehicle-id maintenance-data) }
        (merge vehicle-data {
          previous-service-date: block-height,
          previous-service-mileage: (get odometer-reading vehicle-data),
          operational-status: "active"
        })
      )
      
      (ok true)
    )
  )
)

;; Cancels a scheduled maintenance appointment
(define-public (cancel-service-appointment (maintenance-id uint))
  (begin
    (asserts! (validate-maintenance-identifier maintenance-id) ERR-INVALID-IDENTIFIER)
    
    (let (
      (maintenance-data (unwrap! (map-get? service-history { maintenance-identifier: maintenance-id }) ERR-MAINTENANCE-RECORD-NOT-FOUND))
      (vehicle-data (unwrap! (map-get? fleet-vehicles { vehicle-identifier: (get associated-vehicle-id maintenance-data) }) ERR-VEHICLE-DOES-NOT-EXIST))
    )
      (asserts! (or (is-eq tx-sender (get vehicle-owner vehicle-data)) (is-eq tx-sender contract-administrator)) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (is-eq (get record-status maintenance-data) "scheduled") ERR-MAINTENANCE-ALREADY-COMPLETE)
      
      (map-set service-history
        { maintenance-identifier: maintenance-id }
        (merge maintenance-data { record-status: "cancelled" })
      )
      (ok true)
    )
  )
)

;; Configures maintenance threshold settings for a specific service type
(define-public (configure-service-threshold 
  (service-type (string-ascii 50))
  (mileage-interval uint)
  (day-interval uint)
  (priority uint))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> (len service-type) u0) ERR-INVALID-MAINTENANCE-PARAMETERS)
    (asserts! (<= (len service-type) u50) ERR-INVALID-MAINTENANCE-PARAMETERS)
    (asserts! (> mileage-interval u0) ERR-INVALID-THRESHOLD-VALUE)
    (asserts! (> day-interval u0) ERR-INVALID-THRESHOLD-VALUE)
    (asserts! (<= mileage-interval maximum-interval-mileage) ERR-INVALID-THRESHOLD-VALUE)
    (asserts! (<= day-interval maximum-interval-days) ERR-INVALID-THRESHOLD-VALUE)
    (asserts! (<= priority maximum-priority-level) ERR-INVALID-THRESHOLD-VALUE)
    
    (map-set service-type-thresholds
      { service-category: service-type }
      {
        standard-mileage-interval: mileage-interval,
        standard-day-interval: day-interval,
        urgency-level: priority
      }
    )
    (ok true)
  )
)

;; Retrieves complete information for a specific vehicle
(define-read-only (retrieve-vehicle-data (vehicle-id uint))
  (if (validate-vehicle-identifier vehicle-id)
    (map-get? fleet-vehicles { vehicle-identifier: vehicle-id })
    none
  )
)

;; Retrieves complete maintenance record information
(define-read-only (retrieve-service-record (maintenance-id uint))
  (if (validate-maintenance-identifier maintenance-id)
    (map-get? service-history { maintenance-identifier: maintenance-id })
    none
  )
)

;; Retrieves configured threshold settings for a service type
(define-read-only (retrieve-service-threshold (service-type (string-ascii 50)))
  (if (and (> (len service-type) u0) (<= (len service-type) u50))
    (map-get? service-type-thresholds { service-category: service-type })
    none
  )
)

;; Determines if a vehicle requires maintenance based on current metrics
(define-read-only (check-service-requirement (vehicle-id uint))
  (if (validate-vehicle-identifier vehicle-id)
    (match (map-get? fleet-vehicles { vehicle-identifier: vehicle-id })
      vehicle-data
      (let (
        (distance-since-service (- (get odometer-reading vehicle-data) (get previous-service-mileage vehicle-data)))
        (blocks-since-service (- block-height (get previous-service-date vehicle-data)))
      )
        (or 
          (>= distance-since-service (get service-mileage-interval vehicle-data))
          (>= blocks-since-service (get service-day-interval vehicle-data))
        )
      )
      false
    )
    false
  )
)

;; Returns guidance message for querying vehicles requiring maintenance
(define-read-only (query-vehicles-needing-service)
  (ok "Use off-chain indexing to query vehicles needing maintenance")
)

;; Returns guidance message for querying vehicle maintenance history
(define-read-only (query-vehicle-service-history (vehicle-id uint))
  (if (validate-vehicle-identifier vehicle-id)
    (ok "Use off-chain indexing to query maintenance history")
    ERR-INVALID-IDENTIFIER
  )
)

;; Calculates estimated cost for a specific maintenance service
(define-read-only (estimate-service-cost (vehicle-id uint) (service-type (string-ascii 50)))
  (if (and (validate-vehicle-identifier vehicle-id) (> (len service-type) u0) (<= (len service-type) u50))
    (match (map-get? fleet-vehicles { vehicle-identifier: vehicle-id })
      vehicle-data
      (match (map-get? service-type-thresholds { service-category: service-type })
        threshold-data
        (let ((estimated-base-cost (if (is-eq service-type "oil-change") u50
                            (if (is-eq service-type "tire-rotation") u80
                               (if (is-eq service-type "brake-inspection") u150
                                  (if (is-eq service-type "transmission-service") u300 u100))))))
          (ok estimated-base-cost))
        (ok u100))
      ERR-VEHICLE-DOES-NOT-EXIST)
    ERR-INVALID-IDENTIFIER
  )
)

;; Initialize default service thresholds on contract deployment
(setup-default-service-thresholds)