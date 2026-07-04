using System.Net;
using System.Net.Http.Json;
using Microsoft.AspNetCore.Mvc.Testing;
using TodoApi.Models;
using Xunit;

namespace TodoApi.Tests;

public class TodoControllerIntegrationTests : IClassFixture<WebApplicationFactory<Program>>
{
    private readonly HttpClient _client;

    public TodoControllerIntegrationTests(WebApplicationFactory<Program> factory)
    {
        _client = factory.CreateClient();
    }

    [Fact]
    public async Task GetAll_Returns200()
    {
        var response = await _client.GetAsync("/api/todo");
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
    }

    [Fact]
    public async Task Create_Returns201_WithTodo()
    {
        var dto = new CreateTodoDto { Title = "Integration test todo" };

        var response = await _client.PostAsJsonAsync("/api/todo", dto);
        var todo = await response.Content.ReadFromJsonAsync<Todo>();

        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        Assert.NotNull(todo);
        Assert.Equal("Integration test todo", todo.Title);
    }

    [Fact]
    public async Task GetById_Returns404_WhenNotFound()
    {
        var response = await _client.GetAsync("/api/todo/9999");
        Assert.Equal(HttpStatusCode.NotFound, response.StatusCode);
    }

    [Fact]
    public async Task Delete_Returns204_AfterCreate()
    {
        var create = await _client.PostAsJsonAsync("/api/todo", new CreateTodoDto { Title = "To delete" });
        var todo = await create.Content.ReadFromJsonAsync<Todo>();

        var delete = await _client.DeleteAsync($"/api/todo/{todo!.Id}");
        Assert.Equal(HttpStatusCode.NoContent, delete.StatusCode);
    }
}
