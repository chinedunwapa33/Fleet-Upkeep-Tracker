# Fleet Vehicle Maintenance Scheduler Smart Contract

## Overview

A blockchain-based smart contract for automated fleet vehicle maintenance tracking and scheduling. This contract provides a decentralized solution for managing vehicle registrations, mileage tracking, maintenance records, and automated scheduling based on configurable thresholds.

## Features

- Vehicle fleet registration and management
- Automated maintenance scheduling based on mileage and time intervals
- Comprehensive maintenance record keeping
- Configurable service type thresholds
- Vehicle status tracking (active, maintenance, inactive)
- Cost estimation for maintenance services
- Service history tracking

## Contract Constants

### Error Codes

- `ERR-UNAUTHORIZED-ACCESS (u100)`: User does not have permission to perform the operation
- `ERR-VEHICLE-DOES-NOT-EXIST (u101)`: Vehicle ID not found in the system
- `ERR-INVALID-VEHICLE-PARAMETERS (u102)`: Invalid vehicle registration parameters
- `ERR-MAINTENANCE-RECORD-NOT-FOUND (u103)`: Maintenance record ID not found
- `ERR-INVALID-MAINTENANCE-PARAMETERS (u104)`: Invalid maintenance record parameters
- `ERR-DUPLICATE-ENTRY-EXISTS (u105)`: Entry already exists in the system
- `ERR-INVALID-THRESHOLD-VALUE (u106)`: Threshold value outside acceptable range
- `ERR-MAINTENANCE-ALREADY-COMPLETE (u107)`: Maintenance record already completed
- `ERR-INVALID-DATE-VALUE (u108)`: Invalid date or block height value
- `ERR-VEHICLE-CURRENTLY-IN-SERVICE (u109)`: Vehicle is currently undergoing maintenance
- `ERR-INVALID-STATUS-VALUE (u110)`: Invalid operational status value
- `ERR-INVALID-IDENTIFIER (u111)`: Invalid vehicle or maintenance identifier
- `ERR-INVALID-MILEAGE-VALUE (u112)`: Mileage value outside acceptable range

### Validation Bounds

- Maximum vehicle identifier: 1,000,000
- Maximum maintenance identifier: 1,000,000
- Maximum mileage reading: 10,000,000
- Minimum vehicle year: 1900
- Maximum vehicle year: 2030
- Maximum maintenance cost: 1,000,000
- Maximum interval mileage: 200,000
- Maximum interval days: 7,300
- Maximum priority level: 5

## Data Structures

### Fleet Vehicles Map

Stores comprehensive vehicle information:
- `vehicle-identifier`: Unique vehicle ID
- `vehicle-owner`: Principal address of vehicle owner
- `manufacturer-name`: Vehicle manufacturer (max 50 characters)
- `vehicle-model`: Vehicle model (max 50 characters)
- `production-year`: Year of manufacture
- `odometer-reading`: Current mileage
- `previous-service-date`: Block height of last service
- `previous-service-mileage`: Mileage at last service
- `service-mileage-interval`: Miles between services
- `service-day-interval`: Blocks between services
- `operational-status`: Current status (active/maintenance/inactive)
- `registration-block`: Block height when registered

### Service History Map

Tracks all maintenance records:
- `maintenance-identifier`: Unique maintenance record ID
- `associated-vehicle-id`: Related vehicle ID
- `service-category`: Type of service (max 50 characters)
- `appointment-date`: Scheduled service block height
- `completion-date`: Actual completion block height (optional)
- `service-mileage`: Mileage at time of service
- `service-cost`: Total cost of service
- `technician-notes`: Service notes (max 500 characters)
- `record-status`: Status (scheduled/completed/cancelled)
- `record-creation-block`: Block height when record created

### Service Type Thresholds Map

Configures maintenance intervals by service type:
- `service-category`: Type of service
- `standard-mileage-interval`: Standard miles between services
- `standard-day-interval`: Standard blocks between services
- `urgency-level`: Priority level (1-5)

## Public Functions

### add-vehicle-to-fleet

Registers a new vehicle in the fleet management system.

**Parameters:**
- `manufacturer`: Vehicle manufacturer name (string-ascii 50)
- `model`: Vehicle model (string-ascii 50)
- `year`: Production year (uint)
- `initial-mileage`: Starting odometer reading (uint)
- `mileage-interval`: Miles between maintenance (uint)
- `time-interval`: Blocks between maintenance (uint)

**Returns:** Vehicle ID (uint)

**Example:**
```clarity
(add-vehicle-to-fleet "Toyota" "Camry" u2020 u15000 u5000 u90)
```

### record-vehicle-mileage

Updates the current mileage reading for a vehicle and automatically evaluates maintenance needs.

**Parameters:**
- `vehicle-id`: Unique vehicle identifier (uint)
- `updated-mileage`: New odometer reading (uint)

**Returns:** Success boolean

**Authorization:** Must be vehicle owner

### modify-vehicle-status

Updates the operational status of a vehicle.

**Parameters:**
- `vehicle-id`: Unique vehicle identifier (uint)
- `updated-status`: New status - "active", "maintenance", or "inactive" (string-ascii 20)

**Returns:** Success boolean

**Authorization:** Vehicle owner or contract administrator

### create-service-appointment

Creates a scheduled maintenance appointment for a vehicle.

**Parameters:**
- `vehicle-id`: Unique vehicle identifier (uint)
- `service-type`: Type of maintenance service (string-ascii 50)
- `appointment-block`: Scheduled service block height (uint)

**Returns:** Maintenance record ID (uint)

**Authorization:** Vehicle owner or contract administrator

### finalize-service-record

Marks a scheduled maintenance appointment as completed with cost and notes.

**Parameters:**
- `maintenance-id`: Unique maintenance record identifier (uint)
- `total-cost`: Total service cost (uint)
- `service-notes`: Technician notes (string-ascii 500)

**Returns:** Success boolean

**Authorization:** Vehicle owner or contract administrator

### cancel-service-appointment

Cancels a scheduled maintenance appointment.

**Parameters:**
- `maintenance-id`: Unique maintenance record identifier (uint)

**Returns:** Success boolean

**Authorization:** Vehicle owner or contract administrator

### configure-service-threshold

Configures maintenance threshold settings for a specific service type.

**Parameters:**
- `service-type`: Type of service (string-ascii 50)
- `mileage-interval`: Miles between services (uint)
- `day-interval`: Blocks between services (uint)
- `priority`: Urgency level 1-5 (uint)

**Returns:** Success boolean

**Authorization:** Contract administrator only

## Read-Only Functions

### retrieve-vehicle-data

Retrieves complete information for a specific vehicle.

**Parameters:**
- `vehicle-id`: Unique vehicle identifier (uint)

**Returns:** Vehicle data map or none

### retrieve-service-record

Retrieves complete maintenance record information.

**Parameters:**
- `maintenance-id`: Unique maintenance record identifier (uint)

**Returns:** Maintenance record map or none

### retrieve-service-threshold

Retrieves configured threshold settings for a service type.

**Parameters:**
- `service-type`: Type of service (string-ascii 50)

**Returns:** Threshold configuration map or none

### check-service-requirement

Determines if a vehicle requires maintenance based on current metrics.

**Parameters:**
- `vehicle-id`: Unique vehicle identifier (uint)

**Returns:** Boolean indicating if maintenance is needed

### estimate-service-cost

Calculates estimated cost for a specific maintenance service.

**Parameters:**
- `vehicle-id`: Unique vehicle identifier (uint)
- `service-type`: Type of service (string-ascii 50)

**Returns:** Estimated cost (uint)

### query-vehicles-needing-service

Returns guidance for querying vehicles requiring maintenance.

**Returns:** Guidance message

### query-vehicle-service-history

Returns guidance for querying vehicle maintenance history.

**Parameters:**
- `vehicle-id`: Unique vehicle identifier (uint)

**Returns:** Guidance message or error

## Default Service Types

The contract initializes with four default service types:

1. **oil-change**
   - Mileage interval: 5,000 miles
   - Time interval: 90 blocks
   - Priority: 1
   - Estimated cost: 50

2. **tire-rotation**
   - Mileage interval: 7,500 miles
   - Time interval: 180 blocks
   - Priority: 2
   - Estimated cost: 80

3. **brake-inspection**
   - Mileage interval: 12,000 miles
   - Time interval: 365 blocks
   - Priority: 1
   - Estimated cost: 150

4. **transmission-service**
   - Mileage interval: 30,000 miles
   - Time interval: 730 blocks
   - Priority: 2
   - Estimated cost: 300

## Usage Workflow

1. **Register Vehicle**: Call `add-vehicle-to-fleet` with vehicle details
2. **Update Mileage**: Regularly call `record-vehicle-mileage` as vehicles are driven
3. **Automatic Scheduling**: System automatically creates maintenance appointments when thresholds are met
4. **Complete Service**: Call `finalize-service-record` when maintenance is completed
5. **Track History**: Use read-only functions to retrieve vehicle and service data

## Security Features

- Owner-based authorization for vehicle operations
- Administrator role for system-wide configurations
- Input validation on all parameters
- Status checks to prevent conflicting operations
- Immutable maintenance history records

## Limitations

- Querying multiple vehicles or filtering records requires off-chain indexing
- Block height is used as a time proxy (not calendar dates)
- Cost estimates are simplified and service-type based