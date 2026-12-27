using System.Collections.Generic;
using UnityEngine;

[RequireComponent(typeof(Rigidbody2D))]
public sealed class WormController : MonoBehaviour
{
    [Header("Movement")]
    [SerializeField] private float moveSpeed = 4.5f;
    [SerializeField] private float turnSpeed = 220f;
    [SerializeField] private float boostMultiplier = 1.45f;

    [Header("Body")]
    [SerializeField] private Transform bodySegmentPrefab;
    [SerializeField] private int startingSegments = 8;
    [SerializeField] private float segmentSpacing = 0.28f;
    [SerializeField] private float followTightness = 18f;

    private readonly List<Transform> segments = new List<Transform>();
    private readonly List<Vector3> path = new List<Vector3>();
    private Rigidbody2D body;
    private float steering;
    private bool boosting;
    private const int MaxPathPoints = 1200;

    public int Length => segments.Count + 1;

    private void Awake()
    {
        body = GetComponent<Rigidbody2D>();
        body.gravityScale = 0f;
        body.freezeRotation = true;
        body.interpolation = RigidbodyInterpolation2D.Interpolate;
        path.Add(transform.position);

        for (int i = 0; i < startingSegments; i++)
            AddSegment();
    }

    public void SetInput(float horizontal, bool boost)
    {
        steering = Mathf.Clamp(horizontal, -1f, 1f);
        boosting = boost;
    }

    public void AddSegment()
    {
        if (bodySegmentPrefab == null) return;
        Transform segment = Instantiate(bodySegmentPrefab, transform.position, Quaternion.identity);
        segments.Add(segment);
    }

    private void FixedUpdate()
    {
        float speed = moveSpeed * (boosting ? boostMultiplier : 1f);
        body.MoveRotation(body.rotation - steering * turnSpeed * Time.fixedDeltaTime);
        Vector2 forward = Quaternion.Euler(0f, 0f, body.rotation) * Vector2.up;
        body.MovePosition(body.position + forward * speed * Time.fixedDeltaTime);
        RecordPath();
        FollowBody();
    }

    private void RecordPath()
    {
        if (path.Count == 0 || Vector3.Distance(path[0], transform.position) > segmentSpacing * 0.45f)
        {
            path.Insert(0, transform.position);
            if (path.Count > MaxPathPoints) path.RemoveAt(path.Count - 1);
        }
    }

    private void FollowBody()
    {
        for (int i = 0; i < segments.Count; i++)
        {
            int index = Mathf.Min(Mathf.RoundToInt((i + 1) * segmentSpacing / (segmentSpacing * 0.45f)), path.Count - 1);
            Vector3 target = path[index];
            float t = 1f - Mathf.Exp(-followTightness * Time.fixedDeltaTime);
            segments[i].position = Vector3.Lerp(segments[i].position, target, t);
        }
    }
}
