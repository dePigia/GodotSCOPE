@tool
extends RefCounted

## This script contains the complete history of the values for the monitored properties, which are then displayed in the graphs.


var series: Array[PackedFloat32Array] = []
var first_frame: int = -1
var check_every_n: int = 1
var alarms: Array[int] = []


## A function that returns the number of samples.
func count() -> int:
    return 0 if series.is_empty() else series[0].size()


## Function that returns the number of frames starting at the sample index.
func frame_at(sample_index: int) -> int:
    return first_frame + sample_index * check_every_n


## Function that returns the sample index based on the frame number.
func sample_of_frame(frame: int) -> int:
    return int(round((frame - first_frame) / float(check_every_n)))


## Function that append to the store a batch.
func append_batch(start_frame: int, step: int, n_series: int, flat: PackedFloat32Array) -> void:
    if n_series != series.size() or n_series == 0:
        return

    if first_frame < 0:
        first_frame = start_frame
        check_every_n = step

    var missing: int = sample_of_frame(start_frame) - count()
    for i in maxi(missing, 0):
        for j in n_series:
            series[j].append(NAN)

    var rows: int = int(flat.size() / float(n_series))
    for i in rows:
        for j in n_series:
            series[j].append(flat[i * n_series + j])


## Function that resets all the batches and the alarms.
func reset(n_series: int) -> void:
    series.clear()

    for i in n_series:
        series.append(PackedFloat32Array())

    alarms.clear()
    first_frame = -1
