using TodoApi.Models;
using TodoApi.Services;
using Xunit;

namespace TodoApi.Tests;

public class TodoServiceTests
{
    private readonly ITodoService _sut = new TodoService();

    [Fact]
    public void GetAll_ReturnsEmpty_WhenNoTodosAdded()
    {
        var result = _sut.GetAll();
        Assert.Empty(result);
    }

    [Fact]
    public void Create_AddsTodo_AndReturnsWithId()
    {
        var dto = new CreateTodoDto { Title = "Buy milk" };

        var todo = _sut.Create(dto);

        Assert.Equal(1, todo.Id);
        Assert.Equal("Buy milk", todo.Title);
        Assert.False(todo.IsCompleted);
    }

    [Fact]
    public void GetById_ReturnsTodo_WhenExists()
    {
        _sut.Create(new CreateTodoDto { Title = "Test" });

        var todo = _sut.GetById(1);

        Assert.NotNull(todo);
        Assert.Equal("Test", todo.Title);
    }

    [Fact]
    public void GetById_ReturnsNull_WhenNotFound()
    {
        var todo = _sut.GetById(999);
        Assert.Null(todo);
    }

    [Fact]
    public void Update_ModifiesTodo_WhenExists()
    {
        _sut.Create(new CreateTodoDto { Title = "Old Title" });
        var dto = new UpdateTodoDto { Title = "New Title", IsCompleted = true };

        var updated = _sut.Update(1, dto);

        Assert.NotNull(updated);
        Assert.Equal("New Title", updated.Title);
        Assert.True(updated.IsCompleted);
    }

    [Fact]
    public void Update_ReturnsNull_WhenNotFound()
    {
        var result = _sut.Update(999, new UpdateTodoDto { Title = "X" });
        Assert.Null(result);
    }

    [Fact]
    public void Delete_RemovesTodo_ReturnsTrue()
    {
        _sut.Create(new CreateTodoDto { Title = "Delete me" });

        var result = _sut.Delete(1);

        Assert.True(result);
        Assert.Null(_sut.GetById(1));
    }

    [Fact]
    public void Delete_ReturnsFalse_WhenNotFound()
    {
        var result = _sut.Delete(999);
        Assert.False(result);
    }
}
