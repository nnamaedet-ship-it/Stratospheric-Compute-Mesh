;; title: atmospheric-data-relay
;; version: 1.0.0
;; summary: High-bandwidth data transmission through atmospheric layers
;; description: This contract manages efficient data routing through the stratospheric mesh network,
;;              optimizing transmission paths based on atmospheric conditions and relay node selection.

;; constants
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-INVALID-NODE (err u201))
(define-constant ERR-INSUFFICIENT-BANDWIDTH (err u202))
(define-constant ERR-TRANSMISSION-FAILED (err u203))
(define-constant ERR-ROUTE-NOT-FOUND (err u204))
(define-constant ERR-SIGNAL-QUALITY-LOW (err u205))
(define-constant ERR-INVALID-DATA-SIZE (err u206))
(define-constant ERR-RELAY-OVERLOADED (err u207))
(define-constant ERR-ATMOSPHERIC-INTERFERENCE (err u208))
(define-constant ERR-COST-CALCULATION (err u209))
(define-constant ERR-INVALID-PRIORITY (err u210))
(define-constant ERR-ENCRYPTION-FAILED (err u211))

(define-constant MAX-TRANSMISSION-SIZE u1000000) ;; 1MB max transmission size
(define-constant MIN-SIGNAL-QUALITY u60) ;; Minimum 60% signal quality
(define-constant MAX-HOP-COUNT u8) ;; Maximum 8 relay hops
(define-constant BASE-TRANSMISSION-COST u100) ;; Base cost per transmission
(define-constant BANDWIDTH-UNIT-COST u10) ;; Cost per bandwidth unit
(define-constant HIGH-PRIORITY-MULTIPLIER u150) ;; 1.5x cost for high priority
(define-constant RELAY-SELECTION-LIMIT u5) ;; Max relay candidates to evaluate
(define-constant SIGNAL-DEGRADATION-FACTOR u95) ;; 5% degradation per hop
(define-constant ATMOSPHERIC-THRESHOLD u75) ;; Minimum atmospheric stability
(define-constant CONGESTION-THRESHOLD u80) ;; Network congestion threshold
(define-constant DATA_INTEGRITY_THRESHOLD u98) ;; 98% minimum data integrity
(define-constant RETRY_LIMIT u3) ;; Maximum retry attempts

;; data vars
(define-data-var contract-owner principal tx-sender)
(define-data-var total-transmissions uint u0)
(define-data-var total-data-transmitted uint u0)
(define-data-var network-congestion-level uint u0)
(define-data-var global-signal-quality uint u100)
(define-data-var atmospheric-interference-index uint u0)
(define-data-var relay-pool-size uint u0)
(define-data-var average-transmission-cost uint u0)
(define-data-var failed-transmission-count uint u0)
(define-data-var network-throughput uint u0)

;; data maps
(define-map RelayNodes principal {
  node-id: (string-ascii 32),
  signal-strength: uint,
  available-bandwidth: uint,
  processing-capacity: uint,
  reliability-score: uint,
  current-load: uint,
  last-activity: uint,
  geographic-region: (string-ascii 20),
  operational-status: (string-ascii 10),
  quality-metrics: {
    uptime-percentage: uint,
    error-rate: uint,
    latency-ms: uint,
    packet-loss: uint
  }
})

(define-map TransmissionRoutes uint {
  source-node: principal,
  destination-node: principal,
  relay-path: (list 8 principal),
  total-hops: uint,
  estimated-cost: uint,
  signal-quality: uint,
  bandwidth-required: uint,
  priority-level: uint,
  route-created: uint,
  route-status: (string-ascii 15)
})

(define-map TransmissionHistory uint {
  transmission-id: uint,
  source: principal,
  destination: principal,
  data-size: uint,
  transmission-time: uint,
  completion-time: uint,
  actual-cost: uint,
  success-status: bool,
  signal-quality-achieved: uint,
  retry-count: uint,
  failure-reason: (string-ascii 50)
})

(define-map DataPackets uint {
  packet-id: uint,
  source-node: principal,
  target-node: principal,
  data-hash: (buff 32),
  packet-size: uint,
  priority: uint,
  encryption-level: uint,
  timestamp: uint,
  atmospheric-conditions: uint,
  transmission-status: (string-ascii 15)
})

(define-map BandwidthAllocations principal {
  allocated-bandwidth: uint,
  reserved-bandwidth: uint,
  peak-usage: uint,
  allocation-expiry: uint,
  cost-per-unit: uint,
  usage-statistics: {
    bytes-transmitted: uint,
    packets-processed: uint,
    error-corrections: uint,
    quality-degradations: uint
  }
})

(define-map RelayPerformance principal {
  successful-relays: uint,
  failed-relays: uint,
  total-data-relayed: uint,
  average-response-time: uint,
  quality-score: uint,
  efficiency-rating: uint,
  last-performance-update: uint
})

;; public functions

;; Register a new relay node in the network
(define-public (register-relay-node (node-id (string-ascii 32)) (bandwidth uint) (region (string-ascii 20)))
  (let (
    (caller tx-sender)
  )
    (asserts! (is-none (map-get? RelayNodes caller)) ERR-INVALID-NODE)
    (asserts! (> bandwidth u0) ERR-INSUFFICIENT-BANDWIDTH)
    
    (map-set RelayNodes caller {
      node-id: node-id,
      signal-strength: u85,
      available-bandwidth: bandwidth,
      processing-capacity: (/ bandwidth u10),
      reliability-score: u90,
      current-load: u0,
      last-activity: stacks-block-height,
      geographic-region: region,
      operational-status: "active",
      quality-metrics: {
        uptime-percentage: u95,
        error-rate: u2,
        latency-ms: u50,
        packet-loss: u1
      }
    })
    
    (map-set RelayPerformance caller {
      successful-relays: u0,
      failed-relays: u0,
      total-data-relayed: u0,
      average-response-time: u0,
      quality-score: u90,
      efficiency-rating: u85,
      last-performance-update: stacks-block-height
    })
    
    (map-set BandwidthAllocations caller {
      allocated-bandwidth: bandwidth,
      reserved-bandwidth: u0,
      peak-usage: u0,
      allocation-expiry: (+ stacks-block-height u1440), ;; 24 hours
      cost-per-unit: BANDWIDTH-UNIT-COST,
      usage-statistics: {
        bytes-transmitted: u0,
        packets-processed: u0,
        error-corrections: u0,
        quality-degradations: u0
      }
    })
    
    (var-set relay-pool-size (+ (var-get relay-pool-size) u1))
    (ok true)
  )
)

;; Create optimal transmission route between nodes
(define-public (create-transmission-route (destination principal) (bandwidth-req uint) (priority uint))
  (let (
    (caller tx-sender)
    (route-id (var-get total-transmissions))
    (optimal-route (select-optimal-relay-path caller destination bandwidth-req))
  )
    (asserts! (is-some (map-get? RelayNodes caller)) ERR-INVALID-NODE)
    (asserts! (is-some (map-get? RelayNodes destination)) ERR-INVALID-NODE)
    (asserts! (<= priority u3) ERR-INVALID-PRIORITY)
    (asserts! (> bandwidth-req u0) ERR-INSUFFICIENT-BANDWIDTH)
    (asserts! (>= (var-get global-signal-quality) MIN-SIGNAL-QUALITY) ERR-SIGNAL-QUALITY-LOW)
    
    (let (
      (route-cost (calculate-transmission-cost bandwidth-req (len optimal-route) priority))
      (route-signal-quality (calculate-route-signal-quality optimal-route))
    )
      (asserts! (>= route-signal-quality MIN-SIGNAL-QUALITY) ERR-SIGNAL-QUALITY-LOW)
      
      (map-set TransmissionRoutes route-id {
        source-node: caller,
        destination-node: destination,
        relay-path: optimal-route,
        total-hops: (len optimal-route),
        estimated-cost: route-cost,
        signal-quality: route-signal-quality,
        bandwidth-required: bandwidth-req,
        priority-level: priority,
        route-created: stacks-block-height,
        route-status: "active"
      })
      
      (var-set total-transmissions (+ route-id u1))
      (ok route-id)
    )
  )
)

;; Execute data transmission through established route
(define-public (execute-transmission (route-id uint) (data-size uint) (data-hash (buff 32)))
  (let (
    (caller tx-sender)
    (route-info (unwrap! (map-get? TransmissionRoutes route-id) ERR-ROUTE-NOT-FOUND))
    (transmission-id (var-get total-transmissions))
  )
    (asserts! (is-eq caller (get source-node route-info)) ERR-UNAUTHORIZED)
    (asserts! (<= data-size MAX-TRANSMISSION-SIZE) ERR-INVALID-DATA-SIZE)
    (asserts! (<= (var-get network-congestion-level) CONGESTION_THRESHOLD) ERR-RELAY-OVERLOADED)
    
    (let (
      (route-available (check-route-availability route-info))
      (atmospheric-conditions (var-get atmospheric-interference-index))
    )
      (asserts! route-available ERR-TRANSMISSION-FAILED)
      (asserts! (<= atmospheric-conditions (- u100 ATMOSPHERIC-THRESHOLD)) ERR-ATMOSPHERIC-INTERFERENCE)
      
      (let (
        (transmission-success (process-data-transmission route-info data-size))
        (actual-cost (get estimated-cost route-info))
      )
        (if transmission-success
            (begin
              (map-set TransmissionHistory transmission-id {
                transmission-id: transmission-id,
                source: caller,
                destination: (get destination-node route-info),
                data-size: data-size,
                transmission-time: stacks-block-height,
                completion-time: (+ stacks-block-height u1),
                actual-cost: actual-cost,
                success-status: true,
                signal-quality-achieved: (get signal-quality route-info),
                retry-count: u0,
                failure-reason: ""
              })
              
              (update-network-statistics data-size actual-cost true)
              (update-relay-performance-metrics (get relay-path route-info) data-size true)
              (ok transmission-id)
            )
            (begin
              (var-set failed-transmission-count (+ (var-get failed-transmission-count) u1))
              ERR-TRANSMISSION-FAILED
            )
        )
      )
    )
  )
)

;; Update relay node performance metrics
(define-public (update-relay-metrics (node principal) (signal-strength uint) (current-load uint))
  (let (
    (caller tx-sender)
    (relay-data (unwrap! (map-get? RelayNodes node) ERR-INVALID-NODE))
  )
    (asserts! (or (is-eq caller node) (is-eq caller (var-get contract-owner))) ERR-UNAUTHORIZED)
    (asserts! (<= signal-strength u100) ERR-SIGNAL-QUALITY-LOW)
    (asserts! (<= current-load u100) ERR-RELAY-OVERLOADED)
    
    (map-set RelayNodes node (merge relay-data {
      signal-strength: signal-strength,
      current-load: current-load,
      last-activity: stacks-block-height
    }))
    
    (update-global-signal-quality)
    (ok true)
  )
)

;; Allocate bandwidth for priority transmissions
(define-public (allocate-priority-bandwidth (node principal) (bandwidth-amount uint) (duration uint))
  (let (
    (caller tx-sender)
    (current-allocation (unwrap! (map-get? BandwidthAllocations node) ERR-INVALID-NODE))
    (available-bandwidth (get available-bandwidth (unwrap! (map-get? RelayNodes node) ERR-INVALID-NODE)))
  )
    (asserts! (or (is-eq caller node) (is-eq caller (var-get contract-owner))) ERR-UNAUTHORIZED)
    (asserts! (<= bandwidth-amount available-bandwidth) ERR-INSUFFICIENT-BANDWIDTH)
    
    (map-set BandwidthAllocations node (merge current-allocation {
      reserved-bandwidth: (+ (get reserved-bandwidth current-allocation) bandwidth-amount),
      allocation-expiry: (+ stacks-block-height duration)
    }))
    
    (ok true)
  )
)

;; Update atmospheric interference levels
(define-public (update-atmospheric-conditions (interference-level uint) (pressure-index uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED)
    (asserts! (<= interference-level u100) ERR-ATMOSPHERIC-INTERFERENCE)
    (asserts! (<= pressure-index u200) ERR-ATMOSPHERIC-INTERFERENCE)
    
    (var-set atmospheric-interference-index interference-level)
    (update-network-congestion-level)
    (ok true)
  )
)

;; Process retry for failed transmissions
(define-public (retry-failed-transmission (transmission-id uint) (new-route-id uint))
  (let (
    (caller tx-sender)
    (transmission-history (unwrap! (map-get? TransmissionHistory transmission-id) ERR-TRANSMISSION-FAILED))
    (new-route (unwrap! (map-get? TransmissionRoutes new-route-id) ERR-ROUTE-NOT-FOUND))
  )
    (asserts! (is-eq caller (get source transmission-history)) ERR-UNAUTHORIZED)
    (asserts! (not (get success-status transmission-history)) ERR-TRANSMISSION-FAILED)
    (asserts! (< (get retry-count transmission-history) RETRY_LIMIT) ERR-TRANSMISSION-FAILED)
    
    (let (
      (retry-count (+ (get retry-count transmission-history) u1))
      (retry-success (process-data-transmission new-route (get data-size transmission-history)))
    )
      (map-set TransmissionHistory transmission-id (merge transmission-history {
        retry-count: retry-count,
        success-status: retry-success,
        completion-time: (if retry-success stacks-block-height (get completion-time transmission-history)),
        failure-reason: (if retry-success "" "retry-failed")
      }))
      
      (if retry-success
          (ok "transmission-successful")
          ERR-TRANSMISSION-FAILED)
    )
  )
)

;; read only functions

;; Get relay node information
(define-read-only (get-relay-info (node principal))
  (map-get? RelayNodes node)
)

;; Get transmission route details
(define-read-only (get-route-info (route-id uint))
  (map-get? TransmissionRoutes route-id)
)

;; Get transmission history
(define-read-only (get-transmission-history (transmission-id uint))
  (map-get? TransmissionHistory transmission-id)
)

;; Calculate transmission cost estimate
(define-read-only (estimate-transmission-cost (data-size uint) (hop-count uint) (priority uint))
  (let (
    (base-cost BASE-TRANSMISSION-COST)
    (size-cost (* data-size u1))
    (hop-cost (* hop-count u50))
    (priority-multiplier (if (is-eq priority u3) HIGH-PRIORITY-MULTIPLIER u100))
    (total-cost (/ (* (+ base-cost size-cost hop-cost) priority-multiplier) u100))
  )
    total-cost
  )
)

;; Get network statistics
(define-read-only (get-network-statistics)
  {
    total-transmissions: (var-get total-transmissions),
    total-data-transmitted: (var-get total-data-transmitted),
    network-congestion: (var-get network-congestion-level),
    global-signal-quality: (var-get global-signal-quality),
    atmospheric-interference: (var-get atmospheric-interference-index),
    active-relays: (var-get relay-pool-size),
    average-cost: (var-get average-transmission-cost),
    failed-transmissions: (var-get failed-transmission-count),
    network-throughput: (var-get network-throughput)
  }
)

;; Check optimal relay for destination
(define-read-only (find-optimal-relay (destination principal) (bandwidth-req uint))
  (let (
    (sample-relay tx-sender) ;; Simplified - would implement selection algorithm
  )
    (some sample-relay)
  )
)

;; Get bandwidth allocation details
(define-read-only (get-bandwidth-allocation (node principal))
  (map-get? BandwidthAllocations node)
)

;; Check route availability and quality
(define-read-only (check-route-quality (route-id uint))
  (match (map-get? TransmissionRoutes route-id)
    route-info
    (let (
      (signal-quality (get signal-quality route-info))
      (atmospheric-impact (var-get atmospheric-interference-index))
      (adjusted-quality (- signal-quality (/ atmospheric-impact u2)))
    )
      (>= adjusted-quality MIN-SIGNAL-QUALITY)
    )
    false
  )
)

;; private functions

;; Select optimal relay path between nodes
(define-private (select-optimal-relay-path (source principal) (destination principal) (bandwidth uint))
  (let (
    (sample-path (list source destination)) ;; Simplified path selection
  )
    sample-path
  )
)

;; Calculate transmission cost based on parameters
(define-private (calculate-transmission-cost (bandwidth uint) (hops uint) (priority uint))
  (let (
    (base-cost BASE-TRANSMISSION-COST)
    (bandwidth-cost (* bandwidth BANDWIDTH-UNIT-COST))
    (hop-cost (* hops u25))
    (priority-multiplier (if (> priority u1) HIGH-PRIORITY-MULTIPLIER u100))
    (atmospheric-penalty (* (var-get atmospheric-interference-index) u2))
    (total-cost (+ base-cost bandwidth-cost hop-cost atmospheric-penalty))
    (adjusted-cost (/ (* total-cost priority-multiplier) u100))
  )
    adjusted-cost
  )
)

;; Calculate signal quality along route
(define-private (calculate-route-signal-quality (relay-path (list 8 principal)))
  (let (
    (path-length (len relay-path))
    (base-quality u100)
    (degradation-per-hop (- u100 SIGNAL-DEGRADATION-FACTOR))
    (total-degradation (* path-length degradation-per-hop))
    (route-quality (- base-quality total-degradation))
  )
    (if (> route-quality MIN-SIGNAL-QUALITY) route-quality MIN-SIGNAL-QUALITY)
  )
)

;; Check if route is available for transmission
(define-private (check-route-availability (route-info {source-node: principal, destination-node: principal, relay-path: (list 8 principal), total-hops: uint, estimated-cost: uint, signal-quality: uint, bandwidth-required: uint, priority-level: uint, route-created: uint, route-status: (string-ascii 15)}))
  (let (
    (signal-quality (get signal-quality route-info))
    (current-congestion (var-get network-congestion-level))
    (route-status (get route-status route-info))
  )
    (and (>= signal-quality MIN-SIGNAL-QUALITY)
         (<= current-congestion CONGESTION-THRESHOLD)
         (is-eq route-status "active"))
  )
)

;; Process data transmission through relay network
(define-private (process-data-transmission (route-info {source-node: principal, destination-node: principal, relay-path: (list 8 principal), total-hops: uint, estimated-cost: uint, signal-quality: uint, bandwidth-required: uint, priority-level: uint, route-created: uint, route-status: (string-ascii 15)}) (data-size uint))
  (let (
    (signal-quality (get signal-quality route-info))
    (atmospheric-conditions (var-get atmospheric-interference-index))
    (transmission-probability (- u100 (+ atmospheric-conditions (- u100 signal-quality))))
  )
    (>= transmission-probability u75) ;; 75% success threshold
  )
)

;; Update network performance statistics
(define-private (update-network-statistics (data-size uint) (cost uint) (success bool))
  (begin
    (var-set total-data-transmitted (+ (var-get total-data-transmitted) data-size))
    (var-set average-transmission-cost (/ (+ (* (var-get average-transmission-cost) (var-get total-transmissions)) cost) (+ (var-get total-transmissions) u1)))
    (var-set network-throughput (/ (var-get total-data-transmitted) (+ (var-get total-transmissions) u1)))
    (if (not success) (var-set failed-transmission-count (+ (var-get failed-transmission-count) u1)) false)
  )
)

;; Update relay performance metrics
(define-private (update-relay-performance-metrics (relay-path (list 8 principal)) (data-size uint) (success bool))
  (let (
    (sample-relay (unwrap-panic (element-at relay-path u0))) ;; Simplified - would update all relays in path
  )
    (match (map-get? RelayPerformance sample-relay)
      performance-data
      (map-set RelayPerformance sample-relay (merge performance-data {
        successful-relays: (if success (+ (get successful-relays performance-data) u1) (get successful-relays performance-data)),
        failed-relays: (if success (get failed-relays performance-data) (+ (get failed-relays performance-data) u1)),
        total-data-relayed: (+ (get total-data-relayed performance-data) data-size),
        last-performance-update: stacks-block-height
      }))
      false
    )
  )
)

;; Update global signal quality average
(define-private (update-global-signal-quality)
  (let (
    (sample-quality u85) ;; Simplified - would calculate average from all active relays
    (atmospheric-impact (/ (var-get atmospheric-interference-index) u4))
    (adjusted-quality (- sample-quality atmospheric-impact))
  )
    (var-set global-signal-quality (if (> adjusted-quality MIN-SIGNAL-QUALITY) adjusted-quality MIN-SIGNAL-QUALITY))
  )
)

;; Update network congestion level
(define-private (update-network-congestion-level)
  (let (
    (active-transmissions (var-get total-transmissions))
    (relay-capacity (* (var-get relay-pool-size) u100))
    (congestion-level (if (> relay-capacity u0) (/ (* active-transmissions u100) relay-capacity) u100))
  )
    (var-set network-congestion-level (if (< congestion-level u100) congestion-level u100))
  )
)

