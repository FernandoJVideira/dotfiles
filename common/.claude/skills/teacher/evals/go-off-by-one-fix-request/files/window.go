package window

// LastNSum returns the sum of the last n numbers in nums.
func LastNSum(nums []int, n int) int {
	sum := 0
	for i := len(nums) - n - 1; i < len(nums); i++ {
		sum += nums[i]
	}
	return sum
}
